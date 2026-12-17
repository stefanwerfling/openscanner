import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/document.dart';
import '../services/document_store.dart';
import '../services/image_processing.dart';
import '../widgets/common.dart';

/// Filter und Drehung einer Seite mit Live-Vorschau.
class PageEditorScreen extends StatefulWidget {
  const PageEditorScreen({super.key, required this.document, required this.page});

  final ScanDocument document;
  final ScanPage page;

  @override
  State<PageEditorScreen> createState() => _PageEditorScreenState();
}

class _PageEditorScreenState extends State<PageEditorScreen> {
  final _store = DocumentStore.instance;
  late PageFilter _filter = widget.page.filter;
  late int _rotation = widget.page.rotation;
  File? _preview;
  bool _rendering = false;
  int _requestId = 0;
  final _tempFiles = <File>[];

  @override
  void initState() {
    super.initState();
    _renderPreview();
  }

  @override
  void dispose() {
    for (final f in _tempFiles) {
      f.delete().ignore();
    }
    super.dispose();
  }

  Future<void> _renderPreview() async {
    final request = ++_requestId;
    setState(() => _rendering = true);
    try {
      final dir = await getTemporaryDirectory();
      final out = File(p.join(dir.path, 'preview_${widget.page.id}_$request.jpg'));
      _tempFiles.add(out);
      await renderPageFile(
        src: _store.originalFile(widget.document, widget.page).path,
        dst: out.path,
        filter: _filter,
        rotation: _rotation,
        maxSide: 1400,
        quality: 80,
      );
      if (!mounted || request != _requestId) return;
      setState(() => _preview = out);
    } catch (e) {
      if (mounted) showSnack(context, 'Vorschau fehlgeschlagen: $e');
    } finally {
      if (mounted && request == _requestId) setState(() => _rendering = false);
    }
  }

  void _setFilter(PageFilter f) {
    if (f == _filter) return;
    _filter = f;
    _renderPreview();
  }

  void _rotate(int delta) {
    _rotation = (_rotation + delta) % 4;
    _renderPreview();
  }

  Future<void> _save() async {
    final changed = _filter != widget.page.filter || _rotation != widget.page.rotation;
    if (changed) {
      await runBusy(
        context,
        'Seite wird gespeichert …',
        () => _store.updatePage(widget.document, widget.page, filter: _filter, rotation: _rotation),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seite bearbeiten'),
        actions: [
          TextButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: const Text('Fertig'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: scheme.surfaceContainerHighest,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_preview != null)
                    Image.file(
                      _preview!,
                      key: ValueKey(_preview!.path),
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
                  if (_rendering) const CircularProgressIndicator(),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Nach links drehen',
                        icon: const Icon(Icons.rotate_left),
                        onPressed: () => _rotate(3),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filledTonal(
                        tooltip: 'Nach rechts drehen',
                        icon: const Icon(Icons.rotate_right),
                        onPressed: () => _rotate(1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final f in PageFilter.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(f.label),
                              selected: _filter == f,
                              onSelected: (_) => _setFilter(f),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
