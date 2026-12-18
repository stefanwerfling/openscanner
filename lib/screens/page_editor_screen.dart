import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/auto_enhance.dart';
import '../services/document_store.dart';
import '../services/image_processing.dart';
import '../widgets/common.dart';

/// Filter and rotation of a page with live preview.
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
  late List<double>? _crop = widget.page.crop;
  bool _autoRunning = false;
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
        crop: _crop,
        maxSide: 1400,
        quality: 80,
      );
      if (!mounted || request != _requestId) return;
      setState(() => _preview = out);
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.previewFailed('$e'));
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

  Future<void> _auto() async {
    final l10n = context.l10n;
    setState(() => _autoRunning = true);
    try {
      final plan = await planAutoEnhance(
        _store.originalFile(widget.document, widget.page).path,
        currentCrop: _crop,
      );
      if (!mounted) return;
      final changes = [
        if (plan.crop != null && !_sameCrop(plan.crop, _crop)) l10n.autoCropped,
        if (plan.rotation != null && plan.rotation != _rotation) l10n.autoRotated,
        l10n.autoFilterChosen(plan.filter.label(l10n)),
      ];
      _crop = plan.crop ?? _crop;
      _rotation = plan.rotation ?? _rotation;
      _filter = plan.filter;
      await _renderPreview();
      if (mounted) showSnack(context, changes.join(' · '));
    } catch (e) {
      if (mounted) showSnack(context, l10n.errorWithDetails(describeError(l10n, e)));
    } finally {
      if (mounted) setState(() => _autoRunning = false);
    }
  }

  static bool _sameCrop(List<double>? a, List<double>? b) {
    if (a == null || b == null) return a == b;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 0.005) return false;
    }
    return true;
  }

  Future<void> _save() async {
    final cropChanged = !_sameCrop(_crop, widget.page.crop);
    final changed =
        _filter != widget.page.filter || _rotation != widget.page.rotation || cropChanged;
    if (changed) {
      await runBusy(
        context,
        context.l10n.savingPage,
        () => _store.updatePage(
          widget.document,
          widget.page,
          filter: _filter,
          rotation: _rotation,
          crop: cropChanged ? _crop : null,
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.editPage),
        actions: [
          TextButton.icon(onPressed: _save, icon: const Icon(Icons.check), label: Text(l10n.done)),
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
                  if (_rendering || _autoRunning)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox.square(
                              dimension: 24,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                            if (_autoRunning) ...[
                              const SizedBox(width: 16),
                              Text(l10n.autoWorking),
                            ],
                          ],
                        ),
                      ),
                    ),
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
                        tooltip: l10n.rotateLeft,
                        icon: const Icon(Icons.rotate_left),
                        onPressed: _autoRunning ? null : () => _rotate(3),
                      ),
                      const SizedBox(width: 16),
                      Tooltip(
                        message: l10n.autoTooltip,
                        child: FilledButton.icon(
                          onPressed: _autoRunning ? null : _auto,
                          icon: const Icon(Icons.auto_fix_high),
                          label: Text(l10n.auto),
                        ),
                      ),
                      const SizedBox(width: 16),
                      IconButton.filledTonal(
                        tooltip: l10n.rotateRight,
                        icon: const Icon(Icons.rotate_right),
                        onPressed: _autoRunning ? null : () => _rotate(1),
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
                              label: Text(f.label(l10n)),
                              selected: _filter == f,
                              onSelected: _autoRunning ? null : (_) => _setFilter(f),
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
