import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/document.dart';
import '../models/ocr.dart';
import 'ai_ocr_service.dart';
import 'auto_enhance.dart';
import 'image_processing.dart';
import 'name_suggester.dart';
import 'ocr_service.dart';

/// Result of adding images.
class AddPagesResult {
  const AddPagesResult(this.added, this.failed);
  final int added;
  final int failed;
}

/// Manages all documents and stores them locally on the device.
///
/// Layout on disk:
///   `<AppDocuments>/openscanner/index.json`
///   `<AppDocuments>/openscanner/docs/<docId>/<page files>`
class DocumentStore extends ChangeNotifier {
  DocumentStore({Directory? root}) : _rootOverride = root;

  static final DocumentStore instance = DocumentStore();

  final Directory? _rootOverride;
  final _uuid = const Uuid();
  final List<ScanDocument> _documents = [];
  final List<ScanFolder> _folders = [];
  late Directory _root;

  List<ScanDocument> get documents => List.unmodifiable(_documents);

  List<ScanFolder> get folders => List.unmodifiable(_folders);

  List<ScanDocument> documentsIn(String? folderId) =>
      _documents.where((d) => d.folderId == folderId).toList();

  File get _indexFile => File(p.join(_root.path, 'index.json'));

  Future<void> init() async {
    _root =
        _rootOverride ??
        Directory(p.join((await getApplicationDocumentsDirectory()).path, 'openscanner'));
    await Directory(p.join(_root.path, 'docs')).create(recursive: true);
    _documents.clear();
    _folders.clear();
    if (await _indexFile.exists()) {
      try {
        final data = jsonDecode(await _indexFile.readAsString()) as Map<String, dynamic>;
        _documents.addAll(
          (data['documents'] as List<dynamic>).map(
            (e) => ScanDocument.fromJson(e as Map<String, dynamic>),
          ),
        );
        _folders.addAll(
          (data['folders'] as List<dynamic>? ?? []).map(
            (e) => ScanFolder.fromJson(e as Map<String, dynamic>),
          ),
        );
      } catch (e) {
        debugPrint('Could not read index: $e');
      }
    }
    notifyListeners();
  }

  ScanDocument? byId(String id) {
    for (final d in _documents) {
      if (d.id == id) return d;
    }
    return null;
  }

  String docDir(ScanDocument doc) => p.join(_root.path, 'docs', doc.id);

  File pageFile(ScanDocument doc, ScanPage page) => File(p.join(docDir(doc), page.renderedFile));

  File originalFile(ScanDocument doc, ScanPage page) =>
      File(p.join(docDir(doc), page.originalFile));

  Future<void> _save() async {
    final tmp = File('${_indexFile.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'version': 1,
        'documents': _documents.map((d) => d.toJson()).toList(),
        'folders': _folders.map((f) => f.toJson()).toList(),
      }),
    );
    await tmp.rename(_indexFile.path);
  }

  Future<void> _commit(ScanDocument? touched) async {
    if (touched != null) touched.updatedAt = DateTime.now();
    await _save();
    notifyListeners();
  }

  static String defaultName(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Scan ${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}.${two(t.minute)}';
  }

  /// Creates a new document from the images at [imagePaths].
  ///
  /// Optionally a crop per image ([crops], same length as [imagePaths]) and
  /// a common [filter].
  Future<(ScanDocument, AddPagesResult)> createDocument(
    List<String> imagePaths, {
    String? name,
    String? folderId,
    List<List<double>?>? crops,
    PageFilter filter = PageFilter.original,
  }) async {
    final now = DateTime.now();
    final doc = ScanDocument(
      id: _uuid.v4(),
      name: name ?? defaultName(now),
      createdAt: now,
      updatedAt: now,
      folderId: folderId,
    );
    await Directory(docDir(doc)).create(recursive: true);
    final result = await _importImages(doc, imagePaths, crops: crops, filter: filter);
    _documents.insert(0, doc);
    await _commit(doc);
    return (doc, result);
  }

  Future<AddPagesResult> addPages(
    ScanDocument doc,
    List<String> imagePaths, {
    List<List<double>?>? crops,
    PageFilter filter = PageFilter.original,
  }) async {
    final result = await _importImages(doc, imagePaths, crops: crops, filter: filter);
    await _commit(doc);
    return result;
  }

  Future<AddPagesResult> _importImages(
    ScanDocument doc,
    List<String> imagePaths, {
    List<List<double>?>? crops,
    PageFilter filter = PageFilter.original,
  }) async {
    assert(crops == null || crops.length == imagePaths.length);
    var added = 0;
    var failed = 0;
    for (var i = 0; i < imagePaths.length; i++) {
      final path = imagePaths[i];
      final crop = crops?[i];
      final id = _uuid.v4();
      final ext = p.extension(path).toLowerCase();
      final originalName = '${id}_orig${ext.isEmpty ? '.jpg' : ext}';
      final renderedName = '${id}_${DateTime.now().microsecondsSinceEpoch}.jpg';
      final original = File(p.join(docDir(doc), originalName));
      try {
        await File(path).copy(original.path);
        await renderPageFile(
          src: original.path,
          dst: p.join(docDir(doc), renderedName),
          filter: filter,
          rotation: 0,
          crop: crop,
        );
        doc.pages.add(
          ScanPage(
            id: id,
            originalFile: originalName,
            renderedFile: renderedName,
            filter: filter,
            crop: crop,
          ),
        );
        added++;
      } catch (e) {
        debugPrint('Could not import image $path: $e');
        if (await original.exists()) await original.delete();
        failed++;
      }
    }
    return AddPagesResult(added, failed);
  }

  /// Re-renders the page with a changed filter, rotation or crop. Values
  /// not given are kept; [clearCrop] removes the crop. If the geometry
  /// changes, the recognized text is discarded.
  Future<void> updatePage(
    ScanDocument doc,
    ScanPage page, {
    PageFilter? filter,
    int? rotation,
    List<double>? crop,
    bool clearCrop = false,
  }) async {
    await _renderPage(
      doc,
      page,
      filter ?? page.filter,
      (rotation ?? page.rotation) % 4,
      clearCrop ? null : (crop ?? page.crop),
    );
    await _commit(doc);
  }

  /// Applies [planAutoEnhance] to [page]: the detected crop (if a page was
  /// found), the upright orientation (if it could be determined) and the
  /// best filter.
  Future<AutoPlan> autoEnhance(ScanDocument doc, ScanPage page) async {
    final plan = await planAutoEnhance(originalFile(doc, page).path, currentCrop: page.crop);
    await updatePage(doc, page, filter: plan.filter, rotation: plan.rotation, crop: plan.crop);
    return plan;
  }

  Future<void> applyFilterToAll(ScanDocument doc, PageFilter filter) async {
    for (final page in doc.pages) {
      if (page.filter != filter) {
        await _renderPage(doc, page, filter, page.rotation, page.crop);
      }
    }
    await _commit(doc);
  }

  Future<void> _renderPage(
    ScanDocument doc,
    ScanPage page,
    PageFilter filter,
    int rotation,
    List<double>? crop,
  ) async {
    final newName = '${page.id}_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await renderPageFile(
      src: originalFile(doc, page).path,
      dst: p.join(docDir(doc), newName),
      filter: filter,
      rotation: rotation,
      crop: crop,
      stamps: _stampSpecs(doc, page),
    );
    final geometryChanged = rotation != page.rotation || !listEquals(crop, page.crop);
    final old = pageFile(doc, page);
    page
      ..renderedFile = newName
      ..filter = filter
      ..rotation = rotation
      ..crop = crop;
    if (await old.exists()) await old.delete();
    if (geometryChanged) await _clearOcr(doc, page);
  }

  // --- Text recognition ---------------------------------------------------

  OcrInput ocrInput(ScanDocument doc, ScanPage page) =>
      OcrInput(originalFile(doc, page).path, page.rotation, page.crop);

  Future<void> saveOcr(ScanDocument doc, ScanPage page, PageOcr ocr) async {
    final name = '${page.id}_ocr.json';
    await File(p.join(docDir(doc), name)).writeAsString(jsonEncode(ocr.toJson()));
    page
      ..ocrFile = name
      ..ocrText = ocr.text;
    await _commit(null);
  }

  /// Name suggestions from the text of the first page (see
  /// [suggestDocumentNames]). Recognizes the page if it has no text yet and
  /// stores the result, so the page also becomes searchable. Never throws.
  Future<List<String>> suggestNames(ScanDocument doc) async {
    try {
      if (doc.pages.isEmpty) return const [];
      final page = doc.pages.first;
      var ocr = await loadOcr(doc, page);
      if (ocr == null) {
        if (!OcrService.isSupported) return const [];
        final input = ocrInput(doc, page);
        final fresh = (await OcrService.recognize([input])).first;
        // The page may have been edited or deleted in the meantime.
        if (!_documents.contains(doc) ||
            !doc.pages.contains(page) ||
            page.rotation != input.rotation ||
            !listEquals(page.crop, input.crop)) {
          return const [];
        }
        await saveOcr(doc, page, fresh);
        ocr = fresh;
      }
      return suggestDocumentNames(ocr, fallbackDate: doc.createdAt);
    } catch (e) {
      debugPrint('Name suggestion failed: $e');
      return const [];
    }
  }

  Future<PageOcr?> loadOcr(ScanDocument doc, ScanPage page) async {
    final name = page.ocrFile;
    if (name == null) return null;
    final file = File(p.join(docDir(doc), name));
    if (!await file.exists()) return null;
    try {
      final ocr = PageOcr.fromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
      // Empty results are recognized again: earlier release builds stored
      // an empty text when the recognizer failed.
      return ocr.text.trim().isEmpty ? null : ocr;
    } catch (_) {
      return null;
    }
  }

  /// Returns the recognized text for [pages]. Stored results are reused
  /// (unless [force]); missing pages are recognized and stored.
  Future<List<PageOcr>> ensureOcr(
    ScanDocument doc,
    List<ScanPage> pages, {
    bool force = false,
    void Function(int done, int total)? onProgress,
  }) async {
    final results = List<PageOcr?>.filled(pages.length, null);
    final missing = <int>[];
    for (var i = 0; i < pages.length; i++) {
      if (!force) results[i] = await loadOcr(doc, pages[i]);
      if (results[i] == null) missing.add(i);
    }
    if (missing.isNotEmpty) {
      final fresh = await OcrService.recognize([
        for (final i in missing) ocrInput(doc, pages[i]),
      ], onProgress: onProgress);
      for (var j = 0; j < missing.length; j++) {
        results[missing[j]] = fresh[j];
        await saveOcr(doc, pages[missing[j]], fresh[j]);
      }
    }
    return results.cast<PageOcr>();
  }

  /// AI text recognition for [pages]. Existing results are reused (unless
  /// [force]). The original is sent with crop and rotation, without filter,
  /// scaled down to 2048 px.
  Future<List<String>> ensureAiText(
    ScanDocument doc,
    List<ScanPage> pages, {
    required AiSettings settings,
    required String? key,
    bool force = false,
    void Function(int done, int total)? onProgress,
  }) async {
    final tmp = await getTemporaryDirectory();
    final results = <String>[];
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      if (!force && page.aiText != null) {
        results.add(page.aiText!);
      } else {
        final img = File(p.join(tmp.path, 'ai_${page.id}.jpg'));
        try {
          await renderPageFile(
            src: originalFile(doc, page).path,
            dst: img.path,
            filter: PageFilter.original,
            rotation: page.rotation,
            crop: page.crop,
            maxSide: 2048,
            quality: 85,
          );
          final text = await AiOcrService.transcribe(img, settings: settings, key: key);
          page.aiText = text;
          await _commit(null);
          results.add(text);
        } finally {
          if (await img.exists()) await img.delete();
        }
      }
      onProgress?.call(i + 1, pages.length);
    }
    return results;
  }

  Future<void> _clearOcr(ScanDocument doc, ScanPage page) async {
    final name = page.ocrFile;
    page
      ..ocrFile = null
      ..ocrText = null
      ..aiText = null;
    if (name != null) {
      final file = File(p.join(docDir(doc), name));
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> movePage(ScanDocument doc, int from, int to) async {
    if (from == to) return;
    final page = doc.pages.removeAt(from);
    doc.pages.insert(to, page);
    await _commit(doc);
  }

  Future<void> deletePage(ScanDocument doc, ScanPage page) async {
    doc.pages.remove(page);
    await _clearOcr(doc, page);
    await _deleteStampFiles(doc, page.stamps);
    for (final f in [pageFile(doc, page), originalFile(doc, page)]) {
      if (await f.exists()) await f.delete();
    }
    await _commit(doc);
  }

  Future<void> rename(ScanDocument doc, String name) async {
    doc.name = name.trim().isEmpty ? doc.name : name.trim();
    await _commit(doc);
  }

  Future<void> deleteDocument(ScanDocument doc) async {
    _documents.remove(doc);
    final dir = Directory(docDir(doc));
    if (await dir.exists()) await dir.delete(recursive: true);
    await _commit(null);
  }

  // --- Folders --------------------------------------------------------------

  ScanFolder? folderById(String? id) {
    for (final f in _folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  Future<ScanFolder> createFolder(String name) async {
    final folder = ScanFolder(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? 'New folder' : name.trim(),
      createdAt: DateTime.now(),
    );
    _folders.add(folder);
    await _commit(null);
    return folder;
  }

  Future<void> renameFolder(ScanFolder folder, String name) async {
    if (name.trim().isNotEmpty) folder.name = name.trim();
    await _commit(null);
  }

  /// Deletes the folder; documents in it move to the top level.
  Future<void> deleteFolder(ScanFolder folder) async {
    _folders.remove(folder);
    for (final d in _documents) {
      if (d.folderId == folder.id) d.folderId = null;
    }
    await _commit(null);
  }

  Future<void> moveDocument(ScanDocument doc, String? folderId) async {
    doc.folderId = folderId;
    await _commit(null);
  }

  // --- Signatures -----------------------------------------------------------

  Directory get _signatureDir => Directory(p.join(_root.path, 'signatures'));

  /// Saved signatures (PNG with transparent background).
  Future<List<File>> signatures() async {
    if (!await _signatureDir.exists()) return [];
    final files = await _signatureDir
        .list()
        .where((e) => e is File && e.path.endsWith('.png'))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<File> saveSignature(List<int> pngBytes) async {
    await _signatureDir.create(recursive: true);
    final file = File(
      p.join(_signatureDir.path, 'sig_${DateTime.now().millisecondsSinceEpoch}.png'),
    );
    await file.writeAsBytes(pngBytes);
    return file;
  }

  Future<void> deleteSignature(File file) async {
    if (await file.exists()) await file.delete();
  }

  List<StampSpec> _stampSpecs(ScanDocument doc, ScanPage page) => [
    for (final st in page.stamps) StampSpec(p.join(docDir(doc), st.file), st.x, st.y, st.width),
  ];

  /// Places [image] (e.g. a signature) at the relative position on the
  /// page. The image is copied into the document.
  Future<void> addStamp(
    ScanDocument doc,
    ScanPage page,
    File image, {
    required double x,
    required double y,
    required double width,
  }) async {
    final name = '${page.id}_stamp_${DateTime.now().microsecondsSinceEpoch}.png';
    await image.copy(p.join(docDir(doc), name));
    page.stamps.add(PageStamp(file: name, x: x, y: y, width: width));
    await _renderPage(doc, page, page.filter, page.rotation, page.crop);
    await _commit(doc);
  }

  Future<void> clearStamps(ScanDocument doc, ScanPage page) async {
    final old = [...page.stamps];
    page.stamps.clear();
    await _renderPage(doc, page, page.filter, page.rotation, page.crop);
    await _deleteStampFiles(doc, old);
    await _commit(doc);
  }

  Future<void> _deleteStampFiles(ScanDocument doc, List<PageStamp> stamps) async {
    for (final st in stamps) {
      final f = File(p.join(docDir(doc), st.file));
      if (await f.exists()) await f.delete();
    }
  }
}
