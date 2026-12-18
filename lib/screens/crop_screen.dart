import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/document_store.dart';
import '../services/image_processing.dart';
import '../widgets/common.dart';

/// Re-cropping a page via four freely movable corners.
/// The perspective is corrected when saving.
class CropScreen extends StatefulWidget {
  const CropScreen({super.key, required this.document, required this.page});

  final ScanDocument document;
  final ScanPage page;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  static const _full = [Offset(0, 0), Offset(1, 0), Offset(1, 1), Offset(0, 1)];

  File? _preview;
  Size? _imageSize;
  late List<Offset> _corners;
  int? _active;

  @override
  void initState() {
    super.initState();
    final crop = widget.page.crop;
    _corners = crop == null
        ? [..._full]
        : [for (var i = 0; i < 4; i++) Offset(crop[i * 2], crop[i * 2 + 1])];
    _loadPreview();
  }

  @override
  void dispose() {
    _preview?.delete().ignore();
    super.dispose();
  }

  /// The original without crop, rotation and filter as a downscaled preview.
  Future<void> _loadPreview() async {
    try {
      final dir = await getTemporaryDirectory();
      final out = File(p.join(dir.path, 'crop_${widget.page.id}.jpg'));
      await renderPageFile(
        src: DocumentStore.instance.originalFile(widget.document, widget.page).path,
        dst: out.path,
        filter: PageFilter.original,
        rotation: 0,
        maxSide: 1600,
        quality: 85,
      );
      final decoded = await decodeImageFromList(await out.readAsBytes());
      if (!mounted) return;
      setState(() {
        _preview = out;
        _imageSize = Size(decoded.width.toDouble(), decoded.height.toDouble());
      });
      decoded.dispose();
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.imageLoadFailed('$e'));
    }
  }

  bool get _isFull {
    for (var i = 0; i < 4; i++) {
      if ((_corners[i] - _full[i]).distance > 0.002) return false;
    }
    return true;
  }

  /// Area of the quad (shoelace formula), relative to the image area.
  double get _area {
    var a = 0.0;
    for (var i = 0; i < 4; i++) {
      final p1 = _corners[i];
      final p2 = _corners[(i + 1) % 4];
      a += p1.dx * p2.dy - p2.dx * p1.dy;
    }
    return a.abs() / 2;
  }

  Future<void> _save() async {
    if (!_isFull && _area < 0.01) {
      showSnack(context, context.l10n.cropTooSmall);
      return;
    }
    final crop = _isFull
        ? null
        : [
            for (final c in _corners) ...[c.dx, c.dy],
          ];
    await runBusy(
      context,
      context.l10n.croppingPage,
      () => DocumentStore.instance.updatePage(
        widget.document,
        widget.page,
        crop: crop,
        clearCrop: crop == null,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final size = _imageSize;
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l10n.crop),
        actions: [
          TextButton.icon(
            onPressed: _preview == null ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(l10n.done),
          ),
        ],
      ),
      body: _preview == null || size == null
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, c) {
                // Margin around the image so corners can be grabbed at the image edge.
                const m = _margin;
                final turned = widget.page.rotation.isOdd;
                final shownW = turned ? size.height : size.width;
                final shownH = turned ? size.width : size.height;
                final scale = math.min(
                  (c.maxWidth - 2 * m) / shownW,
                  (c.maxHeight - 2 * m) / shownH,
                );
                final box = Size(size.width * scale, size.height * scale);
                return Center(
                  child: RotatedBox(
                    quarterTurns: widget.page.rotation,
                    child: SizedBox(
                      width: box.width + 2 * m,
                      height: box.height + 2 * m,
                      child: _editor(box),
                    ),
                  ),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => setState(() => _corners = [..._full]),
                icon: const Icon(Icons.fullscreen),
                label: Text(l10n.wholeImage),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _margin = 32.0;

  /// [box] is the image size; the widget is [_margin] larger on every side.
  Widget _editor(Size box) {
    const origin = Offset(_margin, _margin);
    Offset toLocal(Offset n) => origin + Offset(n.dx * box.width, n.dy * box.height);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (d) {
        var best = -1;
        var bestDist = double.infinity;
        for (var i = 0; i < 4; i++) {
          final dist = (toLocal(_corners[i]) - d.localPosition).distance;
          if (dist < bestDist) {
            bestDist = dist;
            best = i;
          }
        }
        setState(() => _active = bestDist <= 72 ? best : null);
      },
      onPanUpdate: (d) {
        final i = _active;
        if (i == null) return;
        final local = d.localPosition - origin;
        setState(() {
          _corners[i] = Offset(
            (local.dx / box.width).clamp(0.0, 1.0),
            (local.dy / box.height).clamp(0.0, 1.0),
          );
        });
      },
      onPanEnd: (_) => setState(() => _active = null),
      child: Stack(
        children: [
          Positioned(
            left: _margin,
            top: _margin,
            width: box.width,
            height: box.height,
            child: Image.file(_preview!, fit: BoxFit.fill),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _QuadPainter(
                [for (final c in _corners) toLocal(c)],
                imageRect: origin & box,
                active: _active,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter(this.points, {required this.imageRect, required this.active, required this.color});

  final List<Offset> points;
  final Rect imageRect;
  final int? active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final quad = Path()..addPolygon(points, true);
    final outside = Path.combine(PathOperation.difference, Path()..addRect(imageRect), quad);
    canvas.drawPath(outside, Paint()..color = Colors.black54);
    canvas.drawPath(
      quad,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (var i = 0; i < points.length; i++) {
      final r = i == active ? 16.0 : 12.0;
      canvas.drawCircle(points[i], r, Paint()..color = Colors.white);
      canvas.drawCircle(
        points[i],
        r,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_QuadPainter old) => true;
}
