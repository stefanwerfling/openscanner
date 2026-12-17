import 'package:flutter/material.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/export_service.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';

/// Auswahl des Exportformats und Teilen.
Future<void> showExportSheet(
  BuildContext context,
  ScanDocument doc, {
  List<ScanPage>? pages,
}) async {
  final list = pages ?? doc.pages;
  if (list.isEmpty) {
    showSnack(context, 'Das Dokument enthält keine Seiten.');
    return;
  }
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('Als PDF teilen'),
            subtitle: Text('${list.length} Seite(n) in einer Datei'),
            onTap: () => Navigator.pop(ctx, 'pdf'),
          ),
          if (OcrService.isSupported)
            ListTile(
              leading: const Icon(Icons.manage_search),
              title: const Text('Als durchsuchbares PDF teilen'),
              subtitle: const Text('Mit erkanntem Text – kopier- und durchsuchbar'),
              onTap: () => Navigator.pop(ctx, 'pdf-ocr'),
            ),
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Als JPG teilen'),
            subtitle: Text(list.length == 1 ? 'Ein Bild' : '${list.length} Bilder'),
            onTap: () => Navigator.pop(ctx, 'jpg'),
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'pdf' || choice == 'pdf-ocr') {
    final searchable = choice == 'pdf-ocr';
    final file = await runBusy(
      context,
      searchable ? 'Text wird erkannt und PDF erstellt …' : 'PDF wird erstellt …',
      () async {
        if (searchable) await DocumentStore.instance.ensureOcr(doc, list);
        return ExportService.buildPdf(doc, pages: list, searchable: searchable);
      },
    );
    if (file != null) {
      try {
        await ExportService.sharePdfFile(file, subject: doc.name);
      } catch (e) {
        if (context.mounted) showSnack(context, 'Teilen fehlgeschlagen: $e');
      }
    }
  } else {
    try {
      await ExportService.shareImages(doc, pages: list);
    } catch (e) {
      if (context.mounted) showSnack(context, 'Teilen fehlgeschlagen: $e');
    }
  }
}
