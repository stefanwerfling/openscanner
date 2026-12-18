import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/document_store.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';
import 'crop_screen.dart';
import 'export_sheet.dart';
import 'ocr_screen.dart';
import 'page_editor_screen.dart';
import 'signature_pad_screen.dart';
import 'signature_place_screen.dart';

/// Full-screen view of the pages with swiping and zooming.
class PageViewerScreen extends StatefulWidget {
  const PageViewerScreen({super.key, required this.document, required this.initialIndex});

  final ScanDocument document;
  final int initialIndex;

  @override
  State<PageViewerScreen> createState() => _PageViewerScreenState();
}

class _PageViewerScreenState extends State<PageViewerScreen> {
  final _store = DocumentStore.instance;
  late final PageController _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  ScanDocument get _doc => widget.document;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ScanPage get _current => _doc.pages[_index.clamp(0, _doc.pages.length - 1)];

  Future<void> _edit() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PageEditorScreen(document: _doc, page: _current),
    ),
  );

  Future<void> _crop() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => CropScreen(document: _doc, page: _current),
    ),
  );

  Future<void> _sign() async {
    final store = _store;
    final page = _current;
    final signatures = await store.signatures();
    if (!mounted) return;
    const create = '__new__';
    const clear = '__clear__';
    final choice = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(ctx.l10n.insertSignature)),
            for (final sig in signatures)
              ListTile(
                title: Container(
                  height: 64,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Image.file(sig, fit: BoxFit.contain),
                ),
                trailing: IconButton(
                  tooltip: ctx.l10n.deleteSignature,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await store.deleteSignature(sig);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
                onTap: () => Navigator.pop(ctx, sig),
              ),
            ListTile(
              leading: const Icon(Icons.draw_outlined),
              title: Text(ctx.l10n.newSignature),
              onTap: () => Navigator.pop(ctx, create),
            ),
            if (page.stamps.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.layers_clear_outlined),
                title: Text(ctx.l10n.removeSignaturesFromPage),
                onTap: () => Navigator.pop(ctx, clear),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == clear) {
      await runBusy(context, context.l10n.removing, () => store.clearStamps(_doc, page));
      return;
    }
    File? signature = choice is File ? choice : null;
    if (choice == create) {
      signature = await Navigator.push<File>(
        context,
        MaterialPageRoute(builder: (_) => const SignaturePadScreen()),
      );
    }
    if (signature == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SignaturePlaceScreen(document: _doc, page: page, signature: signature!),
      ),
    );
  }

  void _ocr() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => OcrScreen(document: _doc, pages: [_current]),
    ),
  );

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: context.l10n.deletePageTitle,
      message: context.l10n.deletePageMessage,
    );
    if (!ok) return;
    await _store.deletePage(_doc, _current);
    if (!mounted) return;
    if (_doc.pages.isEmpty) {
      Navigator.pop(context);
    } else {
      setState(() => _index = _index.clamp(0, _doc.pages.length - 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final pages = _doc.pages;
        if (pages.isEmpty) return const Scaffold();
        final l10n = context.l10n;
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(l10n.pageOf(_index + 1, pages.length)),
          ),
          body: PageView.builder(
            controller: _controller,
            itemCount: pages.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => InteractiveViewer(
              maxScale: 5,
              child: Center(
                child: PageThumbnail(
                  file: _store.pageFile(_doc, pages[i]),
                  cacheWidth: 2000,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          // Floating toolbar over the page.
          extendBody: true,
          bottomNavigationBar: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Material(
              color: const Color(0xE6202020),
              shape: const StadiumBorder(),
              child: IconTheme(
                data: const IconThemeData(color: Colors.white),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      IconButton(
                        tooltip: l10n.edit,
                        icon: const Icon(Icons.tune),
                        onPressed: _edit,
                      ),
                      IconButton(
                        tooltip: l10n.crop,
                        icon: const Icon(Icons.crop),
                        onPressed: _crop,
                      ),
                      IconButton(
                        tooltip: l10n.sign,
                        icon: const Icon(Icons.draw_outlined),
                        onPressed: _sign,
                      ),
                      if (OcrService.isSupported)
                        IconButton(
                          tooltip: l10n.recognizeTextAction,
                          icon: const Icon(Icons.text_snippet_outlined),
                          onPressed: _ocr,
                        ),
                      IconButton(
                        tooltip: l10n.sharePage,
                        icon: const Icon(Icons.share_outlined),
                        onPressed: () => showExportSheet(context, _doc, pages: [_current]),
                      ),
                      IconButton(
                        tooltip: l10n.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _delete,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
