import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/app_settings.dart';
import '../services/document_store.dart';
import '../services/image_processing.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';
import 'live_scan_screen.dart';

enum ScanSource { camera, gallery }

/// Result of an acquisition: images, optionally crops and a filter.
class _Acquired {
  const _Acquired(this.paths, {this.crops, this.filter = PageFilter.original, this.live = false});
  final List<String> paths;
  final List<List<double>?>? crops;
  final PageFilter filter;

  /// From the built-in live scanner (photos are in the cache and deleted afterwards).
  final bool live;
}

Future<_Acquired> _acquire(BuildContext context, ScanSource source) async {
  try {
    if (source == ScanSource.camera &&
        ScanService.cameraSupported &&
        (await AppSettings.load()).liveScanner) {
      if (!context.mounted) return const _Acquired([]);
      final results = await Navigator.push<List<LiveScanResult>>(
        context,
        MaterialPageRoute(builder: (_) => const LiveScanScreen()),
      );
      if (results == null) return const _Acquired([]);
      return _Acquired(
        [for (final r in results) r.path],
        crops: [for (final r in results) r.crop],
        filter: PageFilter.enhanced,
        live: true,
      );
    }
    return _Acquired(
      source == ScanSource.camera
          ? await ScanService.scanWithCamera()
          : await ScanService.importImages(),
    );
  } catch (e) {
    if (context.mounted) showSnack(context, context.l10n.scannerStartFailed('$e'));
    return const _Acquired([]);
  }
}

Future<void> _cleanup(_Acquired a) async {
  if (a.live) {
    for (final path in a.paths) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
  } else {
    await ScanService.cleanup();
  }
}

void _reportFailures(BuildContext context, AddPagesResult r) {
  if (r.failed > 0 && context.mounted) {
    showSnack(context, context.l10n.imagesFailed(r.failed));
  }
}

/// Scans or imports images and creates a new document from them.
Future<ScanDocument?> createDocumentFrom(
  BuildContext context,
  ScanSource source, {
  String? folderId,
}) async {
  final a = await _acquire(context, source);
  if (a.paths.isEmpty || !context.mounted) return null;
  final result = await runBusy(
    context,
    context.l10n.processingPages,
    () => DocumentStore.instance.createDocument(
      a.paths,
      folderId: folderId,
      crops: a.crops,
      filter: a.filter,
    ),
  );
  await _cleanup(a);
  if (result == null || !context.mounted) return null;
  final (doc, stats) = result;
  _reportFailures(context, stats);
  if (doc.pages.isEmpty) {
    await DocumentStore.instance.deleteDocument(doc);
    return null;
  }
  _offerNameSuggestion(context, doc);
  return doc;
}

/// Reads the first page in the background and, if a name can be derived
/// from it, offers it in a snackbar, unless the document was renamed in the
/// meantime.
void _offerNameSuggestion(BuildContext context, ScanDocument doc) {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final store = DocumentStore.instance;
  final original = doc.name;
  store.suggestNames(doc).then((names) {
    if (names.isEmpty || doc.name != original || !store.documents.contains(doc)) return;
    final name = names.first;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.nameSuggestion(name)),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: l10n.apply,
          onPressed: () {
            if (doc.name == original) store.rename(doc, name);
          },
        ),
      ),
    );
  });
}

/// Appends scanned or imported pages to [doc].
Future<void> addPagesTo(BuildContext context, ScanDocument doc, ScanSource source) async {
  final a = await _acquire(context, source);
  if (a.paths.isEmpty || !context.mounted) return;
  final stats = await runBusy(
    context,
    context.l10n.addingPages,
    () => DocumentStore.instance.addPages(doc, a.paths, crops: a.crops, filter: a.filter),
  );
  await _cleanup(a);
  if (stats != null && context.mounted) _reportFailures(context, stats);
}

/// ID card mode: scan front and back and place them at original size on an
/// A4 page.
Future<ScanDocument?> createIdCardDocument(BuildContext context, {String? folderId}) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.badge_outlined),
      title: Text(ctx.l10n.scanIdCard),
      content: Text(ctx.l10n.idCardIntro),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.l10n.start)),
      ],
    ),
  );
  if (go != true || !context.mounted) return null;

  List<String> cards;
  try {
    cards = ScanService.cameraSupported
        ? await ScanService.scanWithCamera(maxPages: 2)
        : await ScanService.importImages();
  } catch (e) {
    if (context.mounted) showSnack(context, context.l10n.scannerStartFailed('$e'));
    return null;
  }
  if (cards.isEmpty || !context.mounted) return null;
  if (cards.length > 2) cards = cards.sublist(0, 2);

  final l10n = context.l10n;
  final result = await runBusy(context, l10n.creatingIdCardPage, () async {
    final dir = await getTemporaryDirectory();
    final composed = p.join(dir.path, 'idcard_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await composeIdCardPage(cards, composed);
    final now = DateTime.now();
    final created = await DocumentStore.instance.createDocument(
      [composed],
      name: l10n.idCardDocumentName(DocumentStore.defaultName(now).substring(5)),
      folderId: folderId,
    );
    await File(composed).delete();
    return created;
  });
  await ScanService.cleanup();
  if (result == null || !context.mounted) return null;
  final (doc, _) = result;
  if (cards.length == 1) showSnack(context, l10n.idCardBackMissing);
  return doc;
}
