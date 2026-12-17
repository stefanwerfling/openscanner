import 'package:flutter/material.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/ocr_service.dart';
import '../widgets/common.dart';
import 'crop_screen.dart';
import 'export_sheet.dart';
import 'ocr_screen.dart';
import 'page_editor_screen.dart';

/// Vollbildansicht der Seiten mit Wischen und Zoomen.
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

  void _ocr() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => OcrScreen(document: _doc, pages: [_current]),
    ),
  );

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: 'Seite löschen?',
      message: 'Die Seite wird endgültig entfernt.',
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
        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text('Seite ${_index + 1} von ${pages.length}'),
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
          bottomNavigationBar: BottomAppBar(
            color: Colors.black,
            child: IconTheme(
              data: const IconThemeData(color: Colors.white),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  IconButton(tooltip: 'Bearbeiten', icon: const Icon(Icons.tune), onPressed: _edit),
                  IconButton(
                    tooltip: 'Zuschneiden',
                    icon: const Icon(Icons.crop),
                    onPressed: _crop,
                  ),
                  if (OcrService.isSupported)
                    IconButton(
                      tooltip: 'Text erkennen',
                      icon: const Icon(Icons.text_snippet_outlined),
                      onPressed: _ocr,
                    ),
                  IconButton(
                    tooltip: 'Seite teilen',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => showExportSheet(context, _doc, pages: [_current]),
                  ),
                  IconButton(
                    tooltip: 'Löschen',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _delete,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
