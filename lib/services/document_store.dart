import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/document.dart';
import '../models/ocr.dart';
import 'image_processing.dart';
import 'ocr_service.dart';

/// Ergebnis beim Hinzufügen von Bildern.
class AddPagesResult {
  const AddPagesResult(this.added, this.failed);
  final int added;
  final int failed;
}

/// Verwaltet alle Dokumente und speichert sie lokal auf dem Gerät.
///
/// Aufbau auf der Platte:
///   `<AppDocuments>/openscanner/index.json`
///   `<AppDocuments>/openscanner/docs/<docId>/<Seitendateien>`
class DocumentStore extends ChangeNotifier {
  DocumentStore({Directory? root}) : _rootOverride = root;

  static final DocumentStore instance = DocumentStore();

  final Directory? _rootOverride;
  final _uuid = const Uuid();
  final List<ScanDocument> _documents = [];
  late Directory _root;

  List<ScanDocument> get documents => List.unmodifiable(_documents);

  File get _indexFile => File(p.join(_root.path, 'index.json'));

  Future<void> init() async {
    _root =
        _rootOverride ??
        Directory(p.join((await getApplicationDocumentsDirectory()).path, 'openscanner'));
    await Directory(p.join(_root.path, 'docs')).create(recursive: true);
    _documents.clear();
    if (await _indexFile.exists()) {
      try {
        final data = jsonDecode(await _indexFile.readAsString()) as Map<String, dynamic>;
        _documents.addAll(
          (data['documents'] as List<dynamic>).map(
            (e) => ScanDocument.fromJson(e as Map<String, dynamic>),
          ),
        );
      } catch (e) {
        debugPrint('Index konnte nicht gelesen werden: $e');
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
      jsonEncode({'version': 1, 'documents': _documents.map((d) => d.toJson()).toList()}),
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

  /// Legt ein neues Dokument aus den Bildern unter [imagePaths] an.
  Future<(ScanDocument, AddPagesResult)> createDocument(
    List<String> imagePaths, {
    String? name,
  }) async {
    final now = DateTime.now();
    final doc = ScanDocument(
      id: _uuid.v4(),
      name: name ?? defaultName(now),
      createdAt: now,
      updatedAt: now,
    );
    await Directory(docDir(doc)).create(recursive: true);
    final result = await _importImages(doc, imagePaths);
    _documents.insert(0, doc);
    await _commit(doc);
    return (doc, result);
  }

  Future<AddPagesResult> addPages(ScanDocument doc, List<String> imagePaths) async {
    final result = await _importImages(doc, imagePaths);
    await _commit(doc);
    return result;
  }

  Future<AddPagesResult> _importImages(ScanDocument doc, List<String> imagePaths) async {
    var added = 0;
    var failed = 0;
    for (final path in imagePaths) {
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
          filter: PageFilter.original,
          rotation: 0,
        );
        doc.pages.add(ScanPage(id: id, originalFile: originalName, renderedFile: renderedName));
        added++;
      } catch (e) {
        debugPrint('Bild $path konnte nicht importiert werden: $e');
        if (await original.exists()) await original.delete();
        failed++;
      }
    }
    return AddPagesResult(added, failed);
  }

  /// Berechnet die Seite mit geändertem Filter, Drehung oder Zuschnitt neu.
  /// Nicht angegebene Werte bleiben erhalten; [clearCrop] entfernt den
  /// Zuschnitt. Ändert sich die Geometrie, wird der erkannte Text verworfen.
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

  // --- Texterkennung -------------------------------------------------------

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

  Future<PageOcr?> loadOcr(ScanDocument doc, ScanPage page) async {
    final name = page.ocrFile;
    if (name == null) return null;
    final file = File(p.join(docDir(doc), name));
    if (!await file.exists()) return null;
    try {
      return PageOcr.fromJson(jsonDecode(await file.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Liefert den erkannten Text für [pages]. Gespeicherte Ergebnisse werden
  /// wiederverwendet (außer bei [force]); fehlende Seiten werden erkannt und
  /// gespeichert.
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

  Future<void> _clearOcr(ScanDocument doc, ScanPage page) async {
    final name = page.ocrFile;
    page
      ..ocrFile = null
      ..ocrText = null;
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
}
