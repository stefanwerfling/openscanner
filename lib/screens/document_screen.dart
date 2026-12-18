import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/document_store.dart';
import '../services/ocr_service.dart';
import '../services/scan_service.dart';
import '../widgets/common.dart';
import 'export_sheet.dart';
import 'ocr_screen.dart';
import 'page_viewer_screen.dart';
import 'scan_actions.dart';

class DocumentScreen extends StatelessWidget {
  const DocumentScreen({super.key, required this.document});

  final ScanDocument document;

  DocumentStore get _store => DocumentStore.instance;

  Future<void> _rename(BuildContext context) async {
    final name = await promptText(context, title: context.l10n.rename, initial: document.name);
    if (name != null) await _store.rename(document, name);
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirm(
      context,
      title: context.l10n.deleteDocumentTitle,
      message: context.l10n.deleteDocumentMessage(document.name),
    );
    if (!ok) return;
    await _store.deleteDocument(document);
    if (context.mounted) Navigator.pop(context);
  }

  void _openPage(BuildContext context, int index) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PageViewerScreen(document: document, initialIndex: index),
    ),
  );

  void _ocr(BuildContext context) {
    if (document.pages.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OcrScreen(document: document, pages: document.pages),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final pages = document.pages;
        final l10n = context.l10n;
        return Scaffold(
          appBar: AppBar(
            title: GestureDetector(
              onTap: () => _rename(context),
              child: Text(document.name, overflow: TextOverflow.ellipsis),
            ),
            actions: [
              IconButton(
                tooltip: l10n.rename,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _rename(context),
              ),
              IconButton(
                tooltip: l10n.share,
                icon: const Icon(Icons.share_outlined),
                onPressed: () => showExportSheet(context, document),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'delete') _delete(context);
                  if (v == 'filter') _applyFilterToAll(context);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'filter', child: Text(l10n.filterAllPages)),
                  PopupMenuItem(value: 'delete', child: Text(l10n.deleteDocument)),
                ],
              ),
            ],
          ),
          body: pages.isEmpty
              ? Center(child: Text(l10n.noPagesHint))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(
                        l10n.pagesReorderHint(pages.length),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: _PageGrid(document: document, onOpen: (i) => _openPage(context, i)),
                    ),
                  ],
                ),
          bottomNavigationBar: BottomAppBar(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                if (ScanService.cameraSupported)
                  _BarAction(
                    icon: Icons.add_a_photo_outlined,
                    label: l10n.scan,
                    onTap: () => addPagesTo(context, document, ScanSource.camera),
                  ),
                _BarAction(
                  icon: Icons.photo_library_outlined,
                  label: l10n.importAction,
                  onTap: () => addPagesTo(context, document, ScanSource.gallery),
                ),
                if (OcrService.isSupported)
                  _BarAction(
                    icon: Icons.text_snippet_outlined,
                    label: l10n.textAction,
                    onTap: () => _ocr(context),
                  ),
                _BarAction(
                  icon: Icons.picture_as_pdf_outlined,
                  label: l10n.share,
                  onTap: () => showExportSheet(context, document),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _applyFilterToAll(BuildContext context) async {
    final filter = await showModalBottomSheet<PageFilter>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in PageFilter.values)
              ListTile(title: Text(f.label(ctx.l10n)), onTap: () => Navigator.pop(ctx, f)),
          ],
        ),
      ),
    );
    if (filter == null || !context.mounted) return;
    await runBusy(
      context,
      context.l10n.applyingFilter,
      () => _store.applyFilterToAll(document, filter),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            const SizedBox(height: 2),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

/// Page grid, reorderable via drag & drop (long press).
class _PageGrid extends StatelessWidget {
  const _PageGrid({required this.document, required this.onOpen});

  final ScanDocument document;
  final void Function(int index) onOpen;

  @override
  Widget build(BuildContext context) {
    final store = DocumentStore.instance;
    final pages = document.pages;
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final columns = (constraints.maxWidth / 170).floor().clamp(2, 8);
        final tileWidth = (constraints.maxWidth - spacing * (columns + 1)) / columns;
        return GridView.builder(
          padding: const EdgeInsets.all(spacing),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 0.72,
          ),
          itemCount: pages.length,
          itemBuilder: (context, i) {
            final page = pages[i];
            Widget tile({bool highlight = false}) => _PageTile(
              file: store.pageFile(document, page),
              number: i + 1,
              highlight: highlight,
              onTap: () => onOpen(i),
            );
            return DragTarget<int>(
              key: ValueKey(page.id),
              onWillAcceptWithDetails: (d) => d.data != i,
              onAcceptWithDetails: (d) => store.movePage(document, d.data, i),
              builder: (context, candidates, _) => LongPressDraggable<int>(
                data: i,
                feedback: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(width: tileWidth, height: tileWidth / 0.72, child: tile()),
                ),
                childWhenDragging: Opacity(opacity: 0.3, child: tile()),
                child: tile(highlight: candidates.isNotEmpty),
              ),
            );
          },
        );
      },
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({
    required this.file,
    required this.number,
    required this.onTap,
    this.highlight = false,
  });

  final File file;
  final int number;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: highlight ? scheme.primary : scheme.outlineVariant,
          width: highlight ? 3 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: PageThumbnail(file: file, fit: BoxFit.contain),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '$number',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
