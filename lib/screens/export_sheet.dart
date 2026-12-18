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
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      final options = [
        _ShareOption(
          'pdf',
          Icons.picture_as_pdf_outlined,
          l10n.shareAsPdf,
          l10n.pagesInOneFile(list.length),
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
        if (OcrService.isSupported)
          _ShareOption(
            'pdf-ocr',
            Icons.manage_search,
            l10n.shareAsSearchablePdf,
            l10n.searchablePdfSubtitle,
            scheme.tertiaryContainer,
            scheme.onTertiaryContainer,
          ),
        _ShareOption(
          'pdf-lock',
          Icons.lock_outline,
          l10n.shareAsPasswordPdf,
          l10n.aes256Encrypted,
          scheme.secondaryContainer,
          scheme.onSecondaryContainer,
        ),
        _ShareOption(
          'jpg',
          Icons.image_outlined,
          l10n.shareAsJpg,
          l10n.imageCount(list.length),
          scheme.surfaceContainerHighest,
          scheme.onSurface,
        ),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.shareSheetTitle(doc.name),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      l10n.pageCount(list.length),
                      style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.25,
                children: [for (final o in options) _ShareTile(option: o)],
              ),
            ],
          ),
        ),
      );
    },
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

class _ShareOption {
  const _ShareOption(this.value, this.icon, this.title, this.subtitle, this.color, this.onColor);

  final String value;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color onColor;
}

class _ShareTile extends StatelessWidget {
  const _ShareTile({required this.option});

  final _ShareOption option;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final o = option;
    return Material(
      color: o.color,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.pop(context, o.value),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(o.icon, color: o.onColor, size: 28),
              const Spacer(),
              Text(
                o.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: o.onColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                o.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: o.onColor.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
