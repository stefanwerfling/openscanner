import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/document_store.dart';
import '../widgets/common.dart';

/// Drawing pad for a new signature. Returns the saved PNG file (transparent
/// background, cropped to the strokes).
class SignaturePadScreen extends StatefulWidget {
  const SignaturePadScreen({super.key});

  @override
  State<SignaturePadScreen> createState() => _SignaturePadScreenState();
}

class _SignaturePadScreenState extends State<SignaturePadScreen> {
  static const _inks = [Color(0xFF111111), Color(0xFF1A3DA8)];
  static const _strokeWidth = 3.5;

  final _strokes = <List<Offset>>[];
  Color _ink = _inks.first;

  Future<void> _save() async {
    if (_strokes.every((s) => s.isEmpty)) {
      showSnack(context, context.l10n.signFirst);
      return;
    }
    final bytes = await _renderPng();
    final file = await DocumentStore.instance.saveSignature(bytes);
    if (mounted) Navigator.pop<File>(context, file);
  }

  /// Draws the strokes at 3× resolution, cropped to their bounds.
  Future<List<int>> _renderPng() async {
    const scale = 3.0;
    const pad = _strokeWidth * 2;
    final points = _strokes.expand((s) => s);
    final minX = points.map((o) => o.dx).reduce(math.min) - pad;
    final minY = points.map((o) => o.dy).reduce(math.min) - pad;
    final maxX = points.map((o) => o.dx).reduce(math.max) + pad;
    final maxY = points.map((o) => o.dy).reduce(math.max) + pad;
    final w = ((maxX - minX) * scale).ceil();
    final h = ((maxY - minY) * scale).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(-minX, -minY);
    _paintStrokes(canvas, _strokes, _ink);
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.newSignature),
        actions: [
          IconButton(
            tooltip: l10n.undo,
            icon: const Icon(Icons.undo),
            onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
          ),
          IconButton(
            tooltip: l10n.clear,
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
          ),
          TextButton.icon(onPressed: _save, icon: const Icon(Icons.check), label: Text(l10n.done)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ColoredBox(
                    color: Colors.white,
                    child: GestureDetector(
                      onPanStart: (d) => setState(() => _strokes.add([d.localPosition])),
                      onPanUpdate: (d) => setState(() => _strokes.last.add(d.localPosition)),
                      child: CustomPaint(
                        painter: _PadPainter(_strokes, _ink),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Text(l10n.inkColor, style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(width: 12),
                  for (final c in _inks)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: GestureDetector(
                        onTap: () => setState(() => _ink = c),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: _ink == c ? scheme.primary : Colors.transparent,
                          child: CircleAvatar(radius: 14, backgroundColor: c),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(l10n.signInWhiteArea, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _paintStrokes(Canvas canvas, List<List<Offset>> strokes, Color ink) {
  final paint = Paint()
    ..color = ink
    ..strokeWidth = _SignaturePadScreenState._strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true;
  for (final s in strokes) {
    if (s.length == 1) {
      canvas.drawCircle(s.first, paint.strokeWidth / 2, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
      continue;
    }
    // Smoothed through midpoints (quadratic Bézier curves).
    final path = Path()..moveTo(s.first.dx, s.first.dy);
    for (var i = 1; i < s.length - 1; i++) {
      final mid = (s[i] + s[i + 1]) / 2;
      path.quadraticBezierTo(s[i].dx, s[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(s.last.dx, s.last.dy);
    canvas.drawPath(path, paint);
  }
}

class _PadPainter extends CustomPainter {
  _PadPainter(this.strokes, this.ink);

  final List<List<Offset>> strokes;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.7;
    canvas.drawLine(
      Offset(24, y),
      Offset(size.width - 24, y),
      Paint()
        ..color = Colors.black26
        ..strokeWidth = 1,
    );
    _paintStrokes(canvas, strokes, ink);
  }

  @override
  bool shouldRepaint(_PadPainter old) => true;
}
