import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/document.dart';
import '../services/app_settings.dart';
import '../services/document_store.dart';
import '../services/image_processing.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';
import 'live_scan_screen.dart';

enum ScanSource { camera, gallery }

/// Ergebnis einer Aufnahme: Bilder, optional Zuschnitte und Filter.
class _Acquired {
  const _Acquired(this.paths, {this.crops, this.filter = PageFilter.original, this.live = false});
  final List<String> paths;
  final List<List<double>?>? crops;
  final PageFilter filter;

  /// Aus dem eigenen Live-Scanner (Fotos liegen im Cache und werden danach gelöscht).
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
    if (context.mounted) showSnack(context, 'Scanner konnte nicht gestartet werden: $e');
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
    showSnack(context, '${r.failed} Bild(er) konnten nicht gelesen werden.');
  }
}

/// Scannt bzw. importiert Bilder und legt daraus ein neues Dokument an.
Future<ScanDocument?> createDocumentFrom(
  BuildContext context,
  ScanSource source, {
  String? folderId,
}) async {
  final a = await _acquire(context, source);
  if (a.paths.isEmpty || !context.mounted) return null;
  final result = await runBusy(
    context,
    'Seiten werden verarbeitet …',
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
  return doc;
}

/// Hängt gescannte bzw. importierte Seiten an [doc] an.
Future<void> addPagesTo(BuildContext context, ScanDocument doc, ScanSource source) async {
  final a = await _acquire(context, source);
  if (a.paths.isEmpty || !context.mounted) return;
  final stats = await runBusy(
    context,
    'Seiten werden hinzugefügt …',
    () => DocumentStore.instance.addPages(doc, a.paths, crops: a.crops, filter: a.filter),
  );
  await _cleanup(a);
  if (stats != null && context.mounted) _reportFailures(context, stats);
}

/// Ausweis-Modus: Vorder- und Rückseite scannen und in Originalgröße auf
/// eine A4-Seite setzen.
Future<ScanDocument?> createIdCardDocument(BuildContext context, {String? folderId}) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.badge_outlined),
      title: const Text('Ausweis scannen'),
      content: const Text(
        'Scanne nacheinander die Vorder- und die Rückseite der Karte. '
        'Beide Seiten werden in Originalgröße (85,6 × 54 mm) auf eine A4-Seite gesetzt.\n\n'
        'Tipp: Karte auf einen dunklen Untergrund legen.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Los')),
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
    if (context.mounted) showSnack(context, 'Scanner konnte nicht gestartet werden: $e');
    return null;
  }
  if (cards.isEmpty || !context.mounted) return null;
  if (cards.length > 2) cards = cards.sublist(0, 2);

  final result = await runBusy(context, 'Ausweisseite wird erstellt …', () async {
    final dir = await getTemporaryDirectory();
    final composed = p.join(dir.path, 'ausweis_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await composeIdCardPage(cards, composed);
    final now = DateTime.now();
    final created = await DocumentStore.instance.createDocument(
      [composed],
      name: 'Ausweis ${DocumentStore.defaultName(now).substring(5)}',
      folderId: folderId,
    );
    await File(composed).delete();
    return created;
  });
  await ScanService.cleanup();
  if (result == null || !context.mounted) return null;
  final (doc, _) = result;
  if (cards.length == 1) showSnack(context, 'Nur eine Seite gescannt – Rückseite fehlt.');
  return doc;
}
