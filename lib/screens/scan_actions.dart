import 'package:flutter/material.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';

enum ScanSource { camera, gallery }

Future<List<String>> _acquire(BuildContext context, ScanSource source) async {
  try {
    return source == ScanSource.camera
        ? await ScanService.scanWithCamera()
        : await ScanService.importImages();
  } catch (e) {
    if (context.mounted) showSnack(context, 'Scanner konnte nicht gestartet werden: $e');
    return const [];
  }
}

void _reportFailures(BuildContext context, AddPagesResult r) {
  if (r.failed > 0 && context.mounted) {
    showSnack(context, '${r.failed} Bild(er) konnten nicht gelesen werden.');
  }
}

/// Scannt bzw. importiert Bilder und legt daraus ein neues Dokument an.
Future<ScanDocument?> createDocumentFrom(
  BuildContext context,
  ScanSource source, {
  String? folderId,
}) async {
  final paths = await _acquire(context, source);
  if (paths.isEmpty || !context.mounted) return null;
  final result = await runBusy(
    context,
    'Seiten werden verarbeitet …',
    () => DocumentStore.instance.createDocument(paths, folderId: folderId),
  );
  await ScanService.cleanup();
  if (result == null || !context.mounted) return null;
  final (doc, stats) = result;
  _reportFailures(context, stats);
  if (doc.pages.isEmpty) {
    await DocumentStore.instance.deleteDocument(doc);
    return null;
  }
  return doc;
}

/// Hängt gescannte bzw. importierte Seiten an [doc] an.
Future<void> addPagesTo(BuildContext context, ScanDocument doc, ScanSource source) async {
  final paths = await _acquire(context, source);
  if (paths.isEmpty || !context.mounted) return;
  final stats = await runBusy(
    context,
    'Seiten werden hinzugefügt …',
    () => DocumentStore.instance.addPages(doc, paths),
  );
  await ScanService.cleanup();
  if (stats != null && context.mounted) _reportFailures(context, stats);
}
