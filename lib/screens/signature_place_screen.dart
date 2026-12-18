import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/document_store.dart';
import '../widgets/common.dart';

/// Place a signature on the page: move it with a finger, size it with a
/// slider.
class SignaturePlaceScreen extends StatefulWidget {
  const SignaturePlaceScreen({
    super.key,
    required this.document,
    required this.page,
    required this.signature,
  });

  final ScanDocument document;
  final ScanPage page;
  final File signature;

  @override
  State<SignaturePlaceScreen> createState() => _SignaturePlaceScreenState();
}

class _SignaturePlaceScreenState extends State<SignaturePlaceScreen> {
  double? _pageAspect;
  double? _sigAspect;

  // Relative to the page: top left corner and width.
  Offset _pos = const Offset(0.55, 0.75);
  double _width = 0.35;

  @override
  void initState() {
    super.initState();
    _loadAspects();
  }

  Future<double> _aspectOf(File file) async {
    final codec = await ui.instantiateImageCodec(await file.readAsBytes(), targetWidth: 64);
    final frame = await codec.getNextFrame();
    final aspect = frame.image.width / frame.image.height;
    frame.image.dispose();
    codec.dispose();
    return aspect;
  }

  Future<void> _loadAspects() async {
    final store = DocumentStore.instance;
    final page = await _aspectOf(store.pageFile(widget.document, widget.page));
    final sig = await _aspectOf(widget.signature);
    if (!mounted) return;
    setState(() {
      _pageAspect = page;
      _sigAspect = sig;
      _clamp();
    });
  }

  /// Height of the signature relative to the page height.
  double get _relHeight => _width / _sigAspect! * _pageAspect!;

  void _clamp() {
    if (_pageAspect == null || _sigAspect == null) return;
    _width = _width.clamp(0.05, 1.0);
    _pos = Offset(
      _pos.dx.clamp(0.0, (1 - _width).clamp(0.0, 1.0)),
      _pos.dy.clamp(0.0, (1 - _relHeight).clamp(0.0, 1.0)),
    );
  }

  Future<void> _save() async {
    await runBusy(
      context,
      context.l10n.insertingSignature,
      () => DocumentStore.instance.addStamp(
        widget.document,
        widget.page,
        widget.signature,
        x: _pos.dx,
        y: _pos.dy,
        width: _width,
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final ready = _pageAspect != null && _sigAspect != null;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.placeSignature),
        actions: [
          TextButton.icon(
            onPressed: ready ? _save : null,
            icon: const Icon(Icons.check),
            label: Text(l10n.insert),
          ),
        ],
      ),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: _pageAspect!,
                        child: LayoutBuilder(builder: (context, c) => _canvas(c.biggest)),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        const Icon(Icons.photo_size_select_small),
                        Expanded(
                          child: Slider(
                            value: _width,
                            min: 0.1,
                            max: 0.8,
                            label: l10n.size,
                            onChanged: (v) => setState(() {
                              _width = v;
                              _clamp();
                            }),
                          ),
                        ),
                        const Icon(Icons.photo_size_select_large),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _canvas(Size box) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(
          child: PageThumbnail(
            file: DocumentStore.instance.pageFile(widget.document, widget.page),
            fit: BoxFit.fill,
          ),
        ),
        Positioned(
          left: _pos.dx * box.width,
          top: _pos.dy * box.height,
          width: _width * box.width,
          height: _relHeight * box.height,
          child: GestureDetector(
            onPanUpdate: (d) => setState(() {
              _pos += Offset(d.delta.dx / box.width, d.delta.dy / box.height);
              _clamp();
            }),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: scheme.primary, width: 1.5),
                color: scheme.primary.withValues(alpha: 0.06),
              ),
              child: Image.file(widget.signature, fit: BoxFit.fill),
            ),
          ),
        ),
      ],
    );
  }
}
