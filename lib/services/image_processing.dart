import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/document.dart';

/// Maximum edge length of stored pages (about A4 at 300 dpi).
const int kMaxPageSide = 3508;

/// Reads [src] and applies crop, size limit and rotation.
///
/// [crop] contains 8 values (x/y for top left, top right, bottom right,
/// bottom left), relative (0–1) to the EXIF-corrected original image.
/// `null` means: whole image.
img.Image _loadGeometry(
  String src,
  List<double>? crop,
  int rotation,
  int maxSide, {
  int minSide = 0,
}) {
  final decoded = img.decodeImage(File(src).readAsBytesSync());
  if (decoded == null) {
    throw const FormatException('Unsupported image format');
  }
  var image = img.bakeOrientation(decoded);
  if (crop != null && crop.length == 8) {
    image = warpPerspective(image, crop, maxSide: maxSide);
  }
  final longest = math.max(image.width, image.height);
  if (longest > maxSide || (minSide > 0 && longest < minSide)) {
    final target = longest > maxSide ? maxSide : minSide;
    image = image.width >= image.height
        ? img.copyResize(image, width: target, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: target, interpolation: img.Interpolation.average);
  }
  if (rotation % 4 != 0) {
    image = img.copyRotate(image, angle: (rotation % 4) * 90);
  }
  return image;
}

/// Reads [src], applies crop, rotation and filter and writes a JPEG to
/// [dst].
///
/// Runs in its own isolate so the UI stays smooth.
Future<void> renderPageFile({
  required String src,
  required String dst,
  required PageFilter filter,
  required int rotation,
  List<double>? crop,
  List<StampSpec> stamps = const [],
  int maxSide = kMaxPageSide,
  int quality = 88,
}) {
  return Isolate.run(() {
    var image = _loadGeometry(src, crop, rotation, maxSide);
    image = applyFilter(image, filter);
    for (final st in stamps) {
      image = applyStamp(image, st);
    }
    File(dst).writeAsBytesSync(img.encodeJpg(image, quality: quality));
  });
}

/// An image to overlay, with absolute path and relative position/width.
class StampSpec {
  const StampSpec(this.path, this.x, this.y, this.width);
  final String path;
  final double x;
  final double y;
  final double width;
}

/// Draws the (transparent) image from [stamp] onto [page].
img.Image applyStamp(img.Image page, StampSpec stamp) {
  final decoded = img.decodeImage(File(stamp.path).readAsBytesSync());
  if (decoded == null) return page;
  final w = math.max(1, (stamp.width * page.width).round());
  final h = math.max(1, (w * decoded.height / decoded.width).round());
  final scaled = img.copyResize(
    decoded,
    width: w,
    height: h,
    interpolation: img.Interpolation.average,
  );
  return img.compositeImage(
    page,
    scaled,
    dstX: (stamp.x * page.width).round(),
    dstY: (stamp.y * page.height).round(),
  );
}

/// Rectifies the quad [quad] (relative, see [_loadGeometry]) into a
/// rectangle. The output size follows from the edge lengths, limited to
/// [maxSide].
img.Image warpPerspective(img.Image source, List<double> quad, {int maxSide = kMaxPageSide}) {
  final src = source.format == img.Format.uint8 && source.numChannels == 3
      ? source
      : source.convert(format: img.Format.uint8, numChannels: 3);
  final sw = src.width;
  final sh = src.height;
  final pts = [for (var i = 0; i < 4; i++) (quad[i * 2] * (sw - 1), quad[i * 2 + 1] * (sh - 1))];
  double dist((double, double) a, (double, double) b) =>
      math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));
  var outW = math.max(dist(pts[0], pts[1]), dist(pts[3], pts[2]));
  var outH = math.max(dist(pts[0], pts[3]), dist(pts[1], pts[2]));
  final scale = math.min(1.0, maxSide / math.max(outW, outH));
  final w = math.max(1, (outW * scale).round());
  final h = math.max(1, (outH * scale).round());

  // Homography from the target rectangle to the source quad.
  final hm = homography([
    (0.0, 0.0),
    ((w - 1).toDouble(), 0.0),
    ((w - 1).toDouble(), (h - 1).toDouble()),
    (0.0, (h - 1).toDouble()),
  ], pts);

  final inBytes = src.getBytes(order: img.ChannelOrder.rgb);
  final out = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final d = hm[6] * x + hm[7] * y + 1;
      var fx = (hm[0] * x + hm[1] * y + hm[2]) / d;
      var fy = (hm[3] * x + hm[4] * y + hm[5]) / d;
      fx = fx.clamp(0.0, sw - 1.001);
      fy = fy.clamp(0.0, sh - 1.001);
      final x0 = fx.floor();
      final y0 = fy.floor();
      final ax = fx - x0;
      final ay = fy - y0;
      final i00 = (y0 * sw + x0) * 3;
      final i10 = i00 + 3;
      final i01 = i00 + sw * 3;
      final i11 = i01 + 3;
      final o = (y * w + x) * 3;
      for (var c = 0; c < 3; c++) {
        final top = inBytes[i00 + c] * (1 - ax) + inBytes[i10 + c] * ax;
        final bottom = inBytes[i01 + c] * (1 - ax) + inBytes[i11 + c] * ax;
        out[o + c] = (top * (1 - ay) + bottom * ay).round();
      }
    }
  }
  return img.Image.fromBytes(width: w, height: h, bytes: out.buffer, numChannels: 3);
}

/// Solves the 8 unknowns of the homography mapping [from] to [to]
/// (Gaussian elimination). Result: [a, b, c, d, e, f, g, h] with
/// x' = (ax + by + c) / (gx + hy + 1), y' = (dx + ey + f) / (gx + hy + 1).
List<double> homography(List<(double, double)> from, List<(double, double)> to) {
  final m = List.generate(8, (_) => List<double>.filled(9, 0));
  for (var i = 0; i < 4; i++) {
    final (x, y) = from[i];
    final (u, v) = to[i];
    m[i * 2] = [x, y, 1, 0, 0, 0, -u * x, -u * y, u];
    m[i * 2 + 1] = [0, 0, 0, x, y, 1, -v * x, -v * y, v];
  }
  for (var col = 0; col < 8; col++) {
    var pivot = col;
    for (var r = col + 1; r < 8; r++) {
      if (m[r][col].abs() > m[pivot][col].abs()) pivot = r;
    }
    final tmp = m[col];
    m[col] = m[pivot];
    m[pivot] = tmp;
    final pv = m[col][col];
    if (pv.abs() < 1e-12) throw const FormatException('Invalid crop');
    for (var k = col; k < 9; k++) {
      m[col][k] /= pv;
    }
    for (var r = 0; r < 8; r++) {
      if (r == col) continue;
      final f = m[r][col];
      if (f == 0) continue;
      for (var k = col; k < 9; k++) {
        m[r][k] -= f * m[col][k];
      }
    }
  }
  return [for (var r = 0; r < 8; r++) m[r][8]];
}

/// Applies [filter] to [source] and returns a new RGB image.
img.Image applyFilter(img.Image source, PageFilter filter) {
  if (filter == PageFilter.original) return source;

  final src = source.format == img.Format.uint8 && source.numChannels == 3
      ? source
      : source.convert(format: img.Format.uint8, numChannels: 3);
  final w = src.width;
  final h = src.height;
  final rgb = src.getBytes(order: img.ChannelOrder.rgb);
  final n = w * h;

  final lum = Uint8List(n);
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    lum[i] = (rgb[j] * 299 + rgb[j + 1] * 587 + rgb[j + 2] * 114) ~/ 1000;
  }

  final out = Uint8List(n * 3);

  switch (filter) {
    case PageFilter.original:
      break;
    case PageFilter.grayscale:
      for (var i = 0, j = 0; i < n; i++, j += 3) {
        out[j] = out[j + 1] = out[j + 2] = lum[i];
      }
    case PageFilter.enhanced:
      final bg = _estimateBackground(lum, w, h);
      final lut = _enhanceLut();
      for (var i = 0, j = 0; i < n; i++, j += 3) {
        final scale = 255.0 / bg[i];
        for (var c = 0; c < 3; c++) {
          final v = (rgb[j + c] * scale).round();
          out[j + c] = lut[v > 255 ? 255 : v];
        }
      }
    case PageFilter.blackWhite:
      final bg = _estimateBackground(lum, w, h);
      for (var i = 0, j = 0; i < n; i++, j += 3) {
        final v = lum[i] * 255.0 / bg[i];
        out[j] = out[j + 1] = out[j + 2] = v < 180 ? 0 : 255;
      }
  }

  return img.Image.fromBytes(width: w, height: h, bytes: out.buffer, numChannels: 3);
}

/// Contrast curve for the "enhanced" filter: paper turns white, text darker.
Uint8List _enhanceLut() {
  final lut = Uint8List(256);
  for (var v = 0; v < 256; v++) {
    final t = (v / 235.0).clamp(0.0, 1.0);
    lut[v] = (255 * math.pow(t, 1.5)).round();
  }
  return lut;
}

/// Estimates the paper brightness for every pixel.
///
/// The image is divided into blocks, the brightest value is taken per
/// block, the grid is dilated and smoothed and then bilinearly interpolated
/// to full size. Dividing a pixel by this value removes shadows and
/// uneven lighting.
Float32List _estimateBackground(Uint8List lum, int w, int h) {
  final bs = math.max(8, (math.max(w, h) / 48).ceil());
  final gw = (w / bs).ceil();
  final gh = (h / bs).ceil();

  var grid = Float32List(gw * gh);
  for (var gy = 0; gy < gh; gy++) {
    final y1 = math.min(h, (gy + 1) * bs);
    for (var gx = 0; gx < gw; gx++) {
      final x1 = math.min(w, (gx + 1) * bs);
      var maxV = 0;
      for (var y = gy * bs; y < y1; y += 2) {
        final row = y * w;
        for (var x = gx * bs; x < x1; x += 2) {
          final v = lum[row + x];
          if (v > maxV) maxV = v;
        }
      }
      grid[gy * gw + gx] = maxV.toDouble();
    }
  }

  grid = _filter3x3(grid, gw, gh, useMax: true);
  grid = _filter3x3(grid, gw, gh, useMax: false);
  grid = _filter3x3(grid, gw, gh, useMax: false);

  // Lower bound prevents extreme brightening of dark photos.
  for (var i = 0; i < grid.length; i++) {
    if (grid[i] < 60) grid[i] = 60;
  }

  final x0 = Int32List(w);
  final x1 = Int32List(w);
  final fx = Float32List(w);
  for (var x = 0; x < w; x++) {
    final g = ((x + 0.5) / bs - 0.5).clamp(0.0, gw - 1.0);
    x0[x] = g.floor();
    x1[x] = math.min(gw - 1, x0[x] + 1);
    fx[x] = g - x0[x];
  }

  final bg = Float32List(w * h);
  final rowBg = Float32List(gw);
  for (var y = 0; y < h; y++) {
    final g = ((y + 0.5) / bs - 0.5).clamp(0.0, gh - 1.0);
    final y0 = g.floor();
    final y1 = math.min(gh - 1, y0 + 1);
    final fy = g - y0;
    for (var gx = 0; gx < gw; gx++) {
      rowBg[gx] = grid[y0 * gw + gx] * (1 - fy) + grid[y1 * gw + gx] * fy;
    }
    final row = y * w;
    for (var x = 0; x < w; x++) {
      bg[row + x] = rowBg[x0[x]] * (1 - fx[x]) + rowBg[x1[x]] * fx[x];
    }
  }
  return bg;
}

Float32List _filter3x3(Float32List src, int w, int h, {required bool useMax}) {
  final out = Float32List(src.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var acc = 0.0;
      var count = 0;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          final v = src[yy * w + xx];
          if (useMax) {
            if (v > acc) acc = v;
          } else {
            acc += v;
          }
          count++;
        }
      }
      out[y * w + x] = useMax ? acc : acc / count;
    }
  }
  return out;
}

/// Variants of an image offered to text recognition.
enum OcrVariant {
  /// Unmodified photo (only rotated).
  plain,

  /// Lighting normalized, contrast increased, grayscale.
  normalized,

  /// Like [normalized], additionally with ruled and table lines removed.
  noLines,
}

/// Creates a JPEG at [dst] prepared for text recognition from [src] and
/// returns its width and height.
Future<(int, int)> renderOcrFile({
  required String src,
  required String dst,
  required int rotation,
  required OcrVariant variant,
  List<double>? crop,
}) {
  return Isolate.run(() {
    // ML Kit works best when characters are 20–40 px tall.
    var image = _loadGeometry(src, crop, rotation, 3000, minSide: 3000);
    if (variant != OcrVariant.plain) {
      image = prepareForOcr(image, removeLines: variant == OcrVariant.noLines);
    }
    File(dst).writeAsBytesSync(img.encodeJpg(image, quality: 92));
    return (image.width, image.height);
  });
}

/// Grayscale image with normalized lighting; optionally without long
/// horizontal and vertical lines (ruled/squared paper, tables).
img.Image prepareForOcr(img.Image source, {bool removeLines = true}) {
  final src = source.format == img.Format.uint8 && source.numChannels == 3
      ? source
      : source.convert(format: img.Format.uint8, numChannels: 3);
  final w = src.width;
  final h = src.height;
  final n = w * h;
  final rgb = src.getBytes(order: img.ChannelOrder.rgb);

  final lum = Uint8List(n);
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    lum[i] = (rgb[j] * 299 + rgb[j + 1] * 587 + rgb[j + 2] * 114) ~/ 1000;
  }
  final bg = _estimateBackground(lum, w, h);

  final lut = _enhanceLut();
  final gray = Uint8List(n);
  for (var i = 0; i < n; i++) {
    final v = (lum[i] * 255.0 / bg[i]).round();
    gray[i] = lut[v > 255 ? 255 : v];
  }

  if (removeLines) {
    final dark = Uint8List(n);
    for (var i = 0; i < n; i++) {
      dark[i] = gray[i] < 200 ? 1 : 0;
    }
    final side = math.max(w, h);
    for (final horizontal in [true, false]) {
      // Horizontal lines are often slanted due to perspective and break into
      // shorter pieces; vertical text strokes must not count as lines, hence a
      // much larger minimum length there.
      final minRun = horizontal ? math.max(30, side ~/ 60) : math.max(60, side ~/ 12);
      final mask = Uint8List(n);
      _markLongRuns(dark, mask, w, h, minRun: minRun, horizontal: horizontal);
      _clearThinRuns(dark, mask, gray, w, h, horizontal: horizontal);
    }
  }

  final out = Uint8List(n * 3);
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    out[j] = out[j + 1] = out[j + 2] = gray[i];
  }
  return img.Image.fromBytes(width: w, height: h, bytes: out.buffer, numChannels: 3);
}

/// Marks dark runs of at least [minRun] pixels in [mask].
/// Small gaps (up to 2 px) within a run are bridged so that slightly
/// slanted or interrupted lines are detected.
void _markLongRuns(
  Uint8List dark,
  Uint8List mask,
  int w,
  int h, {
  required bool horizontal,
  required int minRun,
}) {
  final outer = horizontal ? h : w;
  final inner = horizontal ? w : h;
  int idx(int o, int k) => horizontal ? o * w + k : k * w + o;
  const maxGap = 2;
  for (var o = 0; o < outer; o++) {
    var k = 0;
    while (k < inner) {
      if (dark[idx(o, k)] == 0) {
        k++;
        continue;
      }
      final start = k;
      var end = k;
      var gapLen = 0;
      while (k < inner) {
        if (dark[idx(o, k)] == 1) {
          end = k;
          gapLen = 0;
        } else if (++gapLen > maxGap) {
          break;
        }
        k++;
      }
      if (end - start + 1 >= minRun) {
        for (var t = start; t <= end; t++) {
          mask[idx(o, t)] = 1;
        }
      }
      k = end + 1;
    }
  }
}

/// Removes lines: across the line direction, every dark segment that
/// contains a line pixel and is not thicker than the line itself is
/// painted white. Where text lies on the line, the segment is thicker and
/// is kept.
void _clearThinRuns(
  Uint8List dark,
  Uint8List mask,
  Uint8List gray,
  int w,
  int h, {
  required bool horizontal,
}) {
  // Walk across the line: column by column for horizontal lines.
  final outer = horizontal ? w : h;
  final inner = horizontal ? h : w;
  int idx(int o, int k) => horizontal ? k * w + o : o * w + k;

  // Estimate the typical line thickness (median of segment lengths).
  final hist = Int32List(64);
  void forEachRun(void Function(int o, int start, int end) visit) {
    for (var o = 0; o < outer; o++) {
      var k = 0;
      while (k < inner) {
        if (dark[idx(o, k)] == 0) {
          k++;
          continue;
        }
        final start = k;
        var hasMask = false;
        while (k < inner && dark[idx(o, k)] == 1) {
          if (mask[idx(o, k)] == 1) hasMask = true;
          k++;
        }
        if (hasMask) visit(o, start, k - 1);
      }
    }
  }

  forEachRun((o, s, e) => hist[math.min(63, e - s + 1)]++);
  final total = hist.fold<int>(0, (a, b) => a + b);
  if (total == 0) return;
  var acc = 0;
  var median = 1;
  for (var t = 0; t < 64; t++) {
    acc += hist[t];
    if (acc * 2 >= total) {
      median = t;
      break;
    }
  }
  // Lines are thin; if the median is as thick as a text stroke, text was
  // probably caught – better remove nothing then.
  if (median > math.max(w, h) / 250) return;
  final maxThickness = (median * 1.6).ceil() + 1;

  forEachRun((o, s, e) {
    if (e - s + 1 > maxThickness) return;
    for (var k = s; k <= e; k++) {
      gray[idx(o, k)] = 255;
      dark[idx(o, k)] = 0;
    }
  });
}

/// A4 at 300 dpi.
const int kA4Width = 2480;
const int kA4Height = 3508;

/// ID-1 card (identity card, driving licence, bank card): 85.6 × 54 mm.
const double kIdCardWidthMm = 85.6;
const double kIdCardHeightMm = 54.0;

/// Places the card images [cards] (front, possibly back) at original size
/// one below the other on a white A4 page and saves it as a JPEG.
Future<void> composeIdCardPage(List<String> cards, String dst) {
  return Isolate.run(() {
    const pxPerMm = kA4Width / 210.0;
    final cardW = (kIdCardWidthMm * pxPerMm).round();
    final cardH = (kIdCardHeightMm * pxPerMm).round();
    final page = img.Image(width: kA4Width, height: kA4Height)..clear(img.ColorRgb8(255, 255, 255));

    // Arrange the cards in the upper third of the page, 15 mm apart.
    final gap = (15 * pxPerMm).round();
    final top = (35 * pxPerMm).round();
    for (var i = 0; i < cards.length && i < 2; i++) {
      final decoded = img.decodeImage(File(cards[i]).readAsBytesSync());
      if (decoded == null) throw const FormatException('Unsupported image format');
      var card = img.bakeOrientation(decoded);
      // Rotate cards scanned in portrait orientation to landscape.
      if (card.height > card.width) card = img.copyRotate(card, angle: 90);
      // Fit into the card format (aspect ratio is preserved).
      final scale = math.min(cardW / card.width, cardH / card.height);
      final w = (card.width * scale).round();
      final h = (card.height * scale).round();
      card = img.copyResize(card, width: w, height: h, interpolation: img.Interpolation.average);
      final x = (kA4Width - w) ~/ 2;
      final y = top + i * (cardH + gap) + (cardH - h) ~/ 2;
      img.compositeImage(page, card, dstX: x, dstY: y);
    }
    File(dst).writeAsBytesSync(img.encodeJpg(page, quality: 92));
  });
}

/// Image statistics used by [chooseAutoFilter].
class FilterStats {
  const FilterStats({required this.colorful, required this.midtones, required this.ink});

  /// Share of clearly colored pixels (logos, stamps, colored paper).
  final double colorful;

  /// Share of pixels between ink and paper after lighting normalization
  /// (photos, gray areas, pencil).
  final double midtones;

  /// Share of dark pixels (text).
  final double ink;

  @override
  String toString() =>
      'colorful ${(colorful * 100).toStringAsFixed(1)}% '
      'midtones ${(midtones * 100).toStringAsFixed(1)}% '
      'ink ${(ink * 100).toStringAsFixed(1)}%';
}

FilterStats measureFilterStats(img.Image source) {
  final src = source.format == img.Format.uint8 && source.numChannels == 3
      ? source
      : source.convert(format: img.Format.uint8, numChannels: 3);
  final w = src.width;
  final h = src.height;
  final rgb = src.getBytes(order: img.ChannelOrder.rgb);
  final n = w * h;
  final lum = Uint8List(n);
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    lum[i] = (rgb[j] * 299 + rgb[j + 1] * 587 + rgb[j + 2] * 114) ~/ 1000;
  }
  final bg = _estimateBackground(lum, w, h);
  var colorful = 0, mid = 0, ink = 0;
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    final r = rgb[j], g = rgb[j + 1], b = rgb[j + 2];
    final chroma = math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
    if (chroma > 50 && lum[i] > 40) colorful++;
    final v = lum[i] * 255.0 / bg[i];
    if (v < 110) {
      ink++;
    } else if (v < 215) {
      mid++;
    }
  }
  return FilterStats(colorful: colorful / n, midtones: mid / n, ink: ink / n);
}

/// Picks the filter that suits the page content best:
/// - a photo without a detected page stays [PageFilter.original],
/// - color (logos, stamps, colored paper) or many midtones (pictures,
///   pencil, gray areas) → [PageFilter.enhanced], which keeps them,
/// - clean text only → [PageFilter.blackWhite], the crispest result.
PageFilter chooseAutoFilter(FilterStats s, {required bool pageFound}) {
  // Large colored or gray areas without a page outline: a photo, not a sheet.
  if (!pageFound && (s.midtones > 0.30 || s.colorful > 0.30)) return PageFilter.original;
  // Even a small logo or stamp (well under 1 % of the page) should keep
  // its color.
  if (s.colorful > 0.004) return PageFilter.enhanced;
  if (s.midtones > 0.08) return PageFilter.enhanced;
  return PageFilter.blackWhite;
}
