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
            leading: const Icon(Icons.lock_outline),
            title: const Text('Als PDF mit Passwort teilen'),
            subtitle: const Text('AES-256 verschlüsselt'),
            onTap: () => Navigator.pop(ctx, 'pdf-lock'),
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
  if (choice == 'pdf' || choice == 'pdf-ocr' || choice == 'pdf-lock') {
    var searchable = choice == 'pdf-ocr';
    String? password;
    if (choice == 'pdf-lock') {
      final result = await _askPassword(context);
      if (result == null || !context.mounted) return;
      (password, searchable) = result;
    }
    final file = await runBusy(
      context,
      searchable ? 'Text wird erkannt und PDF erstellt …' : 'PDF wird erstellt …',
      () async {
        if (searchable) await DocumentStore.instance.ensureOcr(doc, list);
        return ExportService.buildPdf(doc, pages: list, searchable: searchable, password: password);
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

/// Fragt Passwort (zweimal) und optional „durchsuchbar“ ab.
Future<(String, bool)?> _askPassword(BuildContext context) {
  final pw1 = TextEditingController();
  final pw2 = TextEditingController();
  var obscure = true;
  var searchable = false;
  String? error;
  return showDialog<(String, bool)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          if (pw1.text.length < 4) {
            setState(() => error = 'Mindestens 4 Zeichen.');
          } else if (pw1.text != pw2.text) {
            setState(() => error = 'Die Passwörter stimmen nicht überein.');
          } else {
            Navigator.pop(ctx, (pw1.text, searchable));
          }
        }

        return AlertDialog(
          icon: const Icon(Icons.lock_outline),
          title: const Text('PDF-Passwort'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Das PDF lässt sich nur mit diesem Passwort öffnen. '
                  'Es wird nirgends gespeichert – bitte merken.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pw1,
                  autofocus: true,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'Passwort',
                    suffixIcon: IconButton(
                      tooltip: obscure ? 'Anzeigen' : 'Verbergen',
                      icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => obscure = !obscure),
                    ),
                  ),
                ),
                TextField(
                  controller: pw2,
                  obscureText: obscure,
                  decoration: InputDecoration(labelText: 'Wiederholen', errorText: error),
                  onSubmitted: (_) => submit(),
                ),
                if (OcrService.isSupported)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: searchable,
                    onChanged: (v) => setState(() => searchable = v ?? false),
                    title: const Text('Durchsuchbar (mit erkanntem Text)'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
            FilledButton(onPressed: submit, child: const Text('Erstellen')),
          ],
        );
      },
    ),
  );
}
