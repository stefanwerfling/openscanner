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
    final name = await promptText(
      context,
      title: context.l10n.rename,
      initial: document.name,
      suggestions: _store.suggestNames(document),
    );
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
        final theme = Theme.of(context);
        final muted = theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
        return Scaffold(
          // The page grid scrolls behind the floating toolbar.
          extendBody: true,
          appBar: AppBar(
            title: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _rename(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(document.name, overflow: TextOverflow.ellipsis),
                  Text(
                    '${l10n.pageCount(pages.length)} · ${formatDate(context, document.updatedAt)}',
                    style: muted,
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                tooltip: l10n.share,
                icon: const Icon(Icons.share_outlined),
                onPressed: () => showExportSheet(context, document),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.more,
                onSelected: (v) {
                  if (v == 'rename') _rename(context);
                  if (v == 'delete') _delete(context);
                  if (v == 'filter') _applyFilterToAll(context);
                  if (v == 'auto') _autoAll(context);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'auto',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.auto_fix_high),
                      title: Text(l10n.autoAllPages),
                    ),
                  ),
                  PopupMenuItem(value: 'rename', child: Text(l10n.rename)),
                  PopupMenuItem(value: 'filter', child: Text(l10n.filterAllPages)),
                  PopupMenuItem(value: 'delete', child: Text(l10n.deleteDocument)),
                ],
              ),
            ],
          ),
          body: pages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(l10n.noPagesHint, textAlign: TextAlign.center),
                  ),
                )
              : Column(
                  children: [
                    if (pages.length > 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.drag_indicator,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: Text(l10n.reorderHint, style: muted)),
                          ],
                        ),
                      ),
                    Expanded(
                      child: _PageGrid(document: document, onOpen: (i) => _openPage(context, i)),
                    ),
                  ],
                ),
          bottomNavigationBar: _BottomBar(
            share: FilledButton.icon(
              onPressed: () => showExportSheet(context, document),
              icon: const Icon(Icons.share_outlined),
              label: Text(l10n.share),
            ),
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
            ],
          ),
        );
      },
    );
  }

  Future<void> _autoAll(BuildContext context) async {
    final l10n = context.l10n;
    final pages = [...document.pages];
    final done = await runBusy(context, l10n.autoAllWorking(pages.length), () async {
      for (final page in pages) {
        if (document.pages.contains(page)) await _store.autoEnhance(document, page);
      }
      return pages.length;
    });
    if (done != null && context.mounted) showSnack(context, l10n.autoAllDone(done));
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

/// Floating toolbar with secondary actions on the left and the share button
/// on the right.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children, required this.share});

  final List<Widget> children;
  final Widget share;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Material(
        elevation: 6,
        shadowColor: Colors.black45,
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        shape: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(children: [...children, const Spacer(), share]),
        ),
      ),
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
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 32,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 20, color: scheme.onSecondaryContainer),
            ),
            const SizedBox(height: 4),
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
          padding: const EdgeInsets.fromLTRB(spacing, spacing, spacing, 120),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 0.72,
          ),
          itemCount: pages.length,
          itemBuilder: (context, i) {
            final page = pages[i];
            Widget tile({bool highlight = false, bool hero = false}) => _PageTile(
              file: store.pageFile(document, page),
              number: i + 1,
              highlight: highlight,
              heroTag: hero && i == 0 ? documentHeroTag(document) : null,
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
                child: tile(highlight: candidates.isNotEmpty, hero: true),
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
    this.heroTag,
  });

  final File file;
  final int number;
  final VoidCallback onTap;
  final bool highlight;

  /// Hero tag for the flight from the document list (first page only).
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: highlight ? BorderSide(color: scheme.primary, width: 3) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: heroTag == null
                      ? PageThumbnail(file: file, fit: BoxFit.contain)
                      : Hero(
                          tag: heroTag!,
                          child: PageThumbnail(file: file, fit: BoxFit.contain),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 26),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$number',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: scheme.onSecondaryContainer),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
