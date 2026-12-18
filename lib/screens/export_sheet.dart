import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/document_store.dart';
import '../services/export_service.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';

/// Choice of the export format and sharing.
Future<void> showExportSheet(
  BuildContext context,
  ScanDocument doc, {
  List<ScanPage>? pages,
}) async {
  final list = pages ?? doc.pages;
  final l10n = context.l10n;
  if (list.isEmpty) {
    showSnack(context, l10n.documentHasNoPages);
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
            title: Text(l10n.shareAsPdf),
            subtitle: Text(l10n.pagesInOneFile(list.length)),
            onTap: () => Navigator.pop(ctx, 'pdf'),
          ),
          if (OcrService.isSupported)
            ListTile(
              leading: const Icon(Icons.manage_search),
              title: Text(l10n.shareAsSearchablePdf),
              subtitle: Text(l10n.searchablePdfSubtitle),
              onTap: () => Navigator.pop(ctx, 'pdf-ocr'),
            ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(l10n.shareAsPasswordPdf),
            subtitle: Text(l10n.aes256Encrypted),
            onTap: () => Navigator.pop(ctx, 'pdf-lock'),
          ),
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: Text(l10n.shareAsJpg),
            subtitle: Text(l10n.imageCount(list.length)),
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
      searchable ? l10n.recognizingAndCreatingPdf : l10n.creatingPdf,
      () async {
        if (searchable) await DocumentStore.instance.ensureOcr(doc, list);
        return ExportService.buildPdf(doc, pages: list, searchable: searchable, password: password);
      },
    );
    if (file != null) {
      try {
        await ExportService.sharePdfFile(file, subject: doc.name);
      } catch (e) {
        if (context.mounted) showSnack(context, l10n.shareFailed('$e'));
      }
    }
  } else {
    try {
      await ExportService.shareImages(doc, pages: list);
    } catch (e) {
      if (context.mounted) showSnack(context, l10n.shareFailed('$e'));
    }
  }
}

/// Asks for the password (twice) and optionally "searchable".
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
        final l10n = ctx.l10n;
        void submit() {
          if (pw1.text.length < 4) {
            setState(() => error = l10n.passwordTooShort);
          } else if (pw1.text != pw2.text) {
            setState(() => error = l10n.passwordsDoNotMatch);
          } else {
            Navigator.pop(ctx, (pw1.text, searchable));
          }
        }

        return AlertDialog(
          icon: const Icon(Icons.lock_outline),
          title: Text(l10n.pdfPassword),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.pdfPasswordInfo),
                const SizedBox(height: 12),
                TextField(
                  controller: pw1,
                  autofocus: true,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: l10n.password,
                    suffixIcon: IconButton(
                      tooltip: obscure ? l10n.show : l10n.hide,
                      icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => obscure = !obscure),
                    ),
                  ),
                ),
                TextField(
                  controller: pw2,
                  obscureText: obscure,
                  decoration: InputDecoration(labelText: l10n.repeatPassword, errorText: error),
                  onSubmitted: (_) => submit(),
                ),
                if (OcrService.isSupported)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: searchable,
                    onChanged: (v) => setState(() => searchable = v ?? false),
                    title: Text(l10n.searchableWithText),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
            FilledButton(onPressed: submit, child: Text(l10n.createPdf)),
          ],
        );
      },
    ),
  );
}
