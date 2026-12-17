import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'image_processing.dart';

/// 8-Bit-Graustufenbild, zeilenweise gespeichert.
class GrayImage {
  GrayImage(this.data, this.width, this.height) : assert(data.length == width * height);

  final Uint8List data;
  final int width;
  final int height;
}

/// Erzeugt aus einem Kamerabild ein verkleinertes Graustufenbild mit
/// höchstens [targetLong] Pixeln Kantenlänge, gedreht um [quarterTurns] × 90°
/// im Uhrzeigersinn.
///
/// Mit Farbebenen ([u], [v] bei YUV 4:2:0 bzw. [bgra]) wird die „Weiße“
/// (kleinster RGB-Kanal) statt der Helligkeit verwendet, siehe
/// [grayFromImage].
GrayImage sampleLuma(
  Uint8List bytes, {
  required int width,
  required int height,
  required int rowStride,
  int pixelStride = 1,
  int channelOffset = 0,
  int targetLong = 240,
  int quarterTurns = 0,
  Uint8List? u,
  Uint8List? v,
  int uvRowStride = 0,
  int uvPixelStride = 1,
  bool bgra = false,
}) {
  final step = math.max(1, (math.max(width, height) / targetLong).ceil());
  final sw = width ~/ step;
  final sh = height ~/ step;
  final turns = quarterTurns % 4;
  final ow = turns.isOdd ? sh : sw;
  final oh = turns.isOdd ? sw : sh;
  final out = Uint8List(ow * oh);
  final yuv = u != null && v != null;
  for (var y = 0; y < sh; y++) {
    final sy = y * step;
    final row = sy * rowStride;
    for (var x = 0; x < sw; x++) {
      final sx = x * step;
      int value;
      if (bgra) {
        final o = row + sx * 4;
        value = math.min(bytes[o], math.min(bytes[o + 1], bytes[o + 2]));
      } else if (yuv) {
        final yy = bytes[row + sx * pixelStride];
        final uvIndex = (sy >> 1) * uvRowStride + (sx >> 1) * uvPixelStride;
        final cb = u[uvIndex] - 128;
        final cr = v[uvIndex] - 128;
        final r = yy + 1.402 * cr;
        final g = yy - 0.344 * cb - 0.714 * cr;
        final bl = yy + 1.772 * cb;
        value = math.min(r, math.min(g, bl)).round().clamp(0, 255);
      } else {
        value = bytes[row + sx * pixelStride + channelOffset];
      }
      final (int dx, int dy) = switch (turns) {
        1 => (sh - 1 - y, x),
        2 => (sw - 1 - x, sh - 1 - y),
        3 => (y, sw - 1 - x),
        _ => (x, y),
      };
      out[dy * ow + dx] = value;
    }
  }
  return GrayImage(out, ow, oh);
}

/// Wandelt ein (EXIF-korrigiertes) Bild in ein verkleinertes Graustufenbild.
///
/// Mit [whiteness] wird statt der Helligkeit der kleinste Farbkanal genutzt:
/// Papier (unbunt, hell) bleibt hell, Haut, Holz und farbiges Licht werden
/// dunkel. So trennt sich das Blatt von der haltenden Hand.
GrayImage grayFromImage(img.Image image, {int targetLong = 480, bool whiteness = false}) {
  final longest = math.max(image.width, image.height);
  var small = image;
  if (longest > targetLong) {
    small = image.width >= image.height
        ? img.copyResize(image, width: targetLong, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: targetLong, interpolation: img.Interpolation.average);
  }
  final rgb = small.getBytes(order: img.ChannelOrder.rgb);
  final n = small.width * small.height;
  final out = Uint8List(n);
  final ch = rgb.length ~/ n;
  for (var i = 0; i < n; i++) {
    final o = i * ch;
    if (ch < 3) {
      out[i] = rgb[o];
    } else if (whiteness) {
      out[i] = math.min(rgb[o], math.min(rgb[o + 1], rgb[o + 2]));
    } else {
      out[i] = (rgb[o] * 77 + rgb[o + 1] * 150 + rgb[o + 2] * 29) >> 8;
    }
  }
  return GrayImage(out, small.width, small.height);
}

/// Erkennt ein helles Blatt und liefert dessen Ecken relativ (0–1) als
/// [x0,y0, …] in der Reihenfolge oben links, oben rechts, unten rechts,
/// unten links – oder `null`, wenn keine Seite sicher erkannt wurde.
///
/// Verfahren (kantenbasiert, robust gegen Hand, Muster und Linien auf dem
/// Blatt):
/// 1. Sobel-Gradienten, Hough-Transformation → lange gerade Kanten.
/// 2. Je zwei eher waagrechte und zwei eher senkrechte Kanten ergeben ein
///    Kandidaten-Viereck.
/// 3. Ein Viereck zählt nur, wenn entlang aller vier Seiten innen deutlich
///    heller ist als außen (verdeckte Stellen, z. B. durch Finger, sind
///    teilweise erlaubt). Unter den gültigen gewinnt das mit der größten
///    gestützten Kantenlänge.
List<double>? detectPage(GrayImage g, {void Function(String reason)? onReject}) {
  List<double>? no(String why) {
    onReject?.call(why);
    return null;
  }

  final w = g.width;
  final h = g.height;
  final n = w * h;
  if (w < 32 || h < 32) return no('zu klein');
  final b = _boxBlur(g.data, w, h);

  // 1. Kantenpixel mit Richtung → Hough-Akkumulator (nur Winkel nahe der
  //    Gradientenrichtung abstimmen: schneller und sauberer).
  const thetas = 180;
  final cosT = Float64List(thetas);
  final sinT = Float64List(thetas);
  for (var t = 0; t < thetas; t++) {
    cosT[t] = math.cos(t * math.pi / thetas);
    sinT[t] = math.sin(t * math.pi / thetas);
  }
  final rhoMax = math.sqrt(w * w + h * h).ceil();
  final rhoSize = 2 * rhoMax + 1;
  final acc = Int32List(thetas * rhoSize);
  var edgeCount = 0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final gx =
          (b[i - w + 1] + 2 * b[i + 1] + b[i + w + 1]) -
          (b[i - w - 1] + 2 * b[i - 1] + b[i + w - 1]);
      final gy =
          (b[i + w - 1] + 2 * b[i + w] + b[i + w + 1]) -
          (b[i - w - 1] + 2 * b[i - w] + b[i - w + 1]);
      if (gx.abs() + gy.abs() < _edgeThreshold) continue;
      edgeCount++;
      var phi = math.atan2(gy, gx) * 180 / math.pi;
      if (phi < 0) phi += 180;
      final center = phi.round();
      for (var d = -10; d <= 10; d++) {
        final t = (center + d) % thetas;
        final rho = (x * cosT[t] + y * sinT[t]).round() + rhoMax;
        acc[t * rhoSize + rho]++;
      }
    }
  }
  if (edgeCount < 40) return no('keine Kanten');

  // 2. Spitzen im Akkumulator (lokale Maxima) = Kandidatenkanten.
  final minVotes = (math.min(w, h) * 0.12).round();
  final peaks = <(int votes, int t, int rho)>[];
  for (var t = 0; t < thetas; t++) {
    for (var r = 0; r < rhoSize; r++) {
      final v = acc[t * rhoSize + r];
      if (v < minVotes) continue;
      var isMax = true;
      for (var dt = -4; dt <= 4 && isMax; dt++) {
        final tt = t + dt;
        if (tt < 0 || tt >= thetas) continue;
        for (var dr = -5; dr <= 5; dr++) {
          final rr = r + dr;
          if (rr < 0 || rr >= rhoSize || (dt == 0 && dr == 0)) continue;
          final o = acc[tt * rhoSize + rr];
          if (o > v || (o == v && (dt < 0 || (dt == 0 && dr < 0)))) {
            isMax = false;
            break;
          }
        }
      }
      if (isMax) peaks.add((v, t, r - rhoMax));
    }
  }
  peaks.sort((a, c) => c.$1.compareTo(a.$1));
  final horiz = <(double, double, double)>[];
  final vert = <(double, double, double)>[];
  for (final (_, t, rho) in peaks) {
    final line = (cosT[t], sinT[t], rho.toDouble());
    if (t >= 45 && t < 135) {
      if (horiz.length < _maxLines) horiz.add(line);
    } else if (vert.length < _maxLines) {
      vert.add(line);
    }
  }
  if (horiz.length < 2 || vert.length < 2) return no('zu wenig Kanten');

  // 3. Seiten einzeln bewerten (zwischengespeichert): Seite = Linie plus
  //    die beiden begrenzenden Linien der anderen Richtung.
  final hv = [
    for (final hl in horiz) [for (final vl in vert) _intersect(hl, vl)],
  ];
  final hSide = <int, (double, double, double)>{}; // Stützung, Länge, Innenhelligkeit
  final vSide = <int, (double, double, double)>{};
  (double, double, double) side(
    Map<int, (double, double, double)> cache,
    int key,
    (double, double) p0,
    (double, double) p1,
    (double, double) towards,
  ) => cache[key] ??= _sideSupport(b, w, h, p0, p1, towards);

  List<(double, double)>? bestQuad;
  var bestScore = 0.0;
  for (var a = 0; a < horiz.length; a++) {
    for (var c = a + 1; c < horiz.length; c++) {
      for (var v1 = 0; v1 < vert.length; v1++) {
        for (var v2 = v1 + 1; v2 < vert.length; v2++) {
          final p00 = hv[a][v1];
          final p01 = hv[a][v2];
          final p11 = hv[c][v2];
          final p10 = hv[c][v1];
          if (p00 == null || p01 == null || p11 == null || p10 == null) continue;
          final raw = [p00, p01, p11, p10];
          if (raw.any((p) => p.$1 < -2 || p.$2 < -2 || p.$1 > w + 1 || p.$2 > h + 1)) continue;
          final area = _polygonArea(raw);
          if (area < n * 0.08 || area > n * 0.97) continue;
          if (!_isConvex(raw)) continue;
          final mid = (
            (p00.$1 + p01.$1 + p11.$1 + p10.$1) / 4,
            (p00.$2 + p01.$2 + p11.$2 + p10.$2) / 4,
          );
          // Innenseite einer Linie = Seite, auf der der Mittelpunkt liegt.
          int inner((double, double, double) l) => mid.$1 * l.$1 + mid.$2 * l.$2 > l.$3 ? 1 : 0;
          final s1 = side(hSide, ((a * 64 + v1) * 64 + v2) * 2 + inner(horiz[a]), p00, p01, mid);
          if (s1.$1 < 0.5) continue;
          final s2 = side(hSide, ((c * 64 + v1) * 64 + v2) * 2 + inner(horiz[c]), p10, p11, mid);
          if (s2.$1 < 0.5) continue;
          final s3 = side(vSide, ((v1 * 64 + a) * 64 + c) * 2 + inner(vert[v1]), p00, p10, mid);
          if (s3.$1 < 0.5) continue;
          final s4 = side(vSide, ((v2 * 64 + a) * 64 + c) * 2 + inner(vert[v2]), p01, p11, mid);
          if (s4.$1 < 0.5) continue;
          if ((s1.$1 + s2.$1 + s3.$1 + s4.$1) / 4 < 0.72) continue;
          final q = _orderCorners(raw);
          if (!_anglesPlausible(q)) continue;
          // Innen entlang jeder Seite muss Papier sein: Ist es an einer Seite
          // deutlich dunkler als an der hellsten, ragt das Viereck dort über
          // das Blatt hinaus (z. B. bis zu einer Kante im Hintergrund).
          final ref = math.max(math.max(s1.$3, s2.$3), math.max(s3.$3, s4.$3));
          if (ref <= 0) continue;
          final paper = math.min(math.min(s1.$3, s2.$3), math.min(s3.$3, s4.$3)) / ref;
          if (paper < 0.55) continue;
          final score = (s1.$2 + s2.$2 + s3.$2 + s4.$2) * paper;
          if (score > bestScore) {
            bestScore = score;
            bestQuad = q;
          }
        }
      }
    }
  }
  if (bestQuad == null) return no('kein gestütztes Viereck');
  final refined = _refine(b, w, h, bestQuad);
  return [
    for (final (x, y) in refined) ...[(x / (w - 1)).clamp(0.0, 1.0), (y / (h - 1)).clamp(0.0, 1.0)],
  ];
}

/// Höchstzahl Kandidatenkanten je Richtung.
const int _maxLines = 24;

/// Mindest-Gradient (Sobel, |gx|+|gy|) für Kantenpixel.
const int _edgeThreshold = 70;

/// Schnittpunkt zweier Geraden x·cos + y·sin = rho.
(double, double)? _intersect((double, double, double) l1, (double, double, double) l2) {
  final det = l1.$1 * l2.$2 - l1.$2 * l2.$1;
  if (det.abs() < 1e-6) return null;
  return ((l1.$3 * l2.$2 - l1.$2 * l2.$3) / det, (l1.$1 * l2.$3 - l1.$3 * l2.$1) / det);
}

bool _isConvex(List<(double, double)> q) {
  var sign = 0;
  for (var i = 0; i < 4; i++) {
    final c = _cross(q[i], q[(i + 1) % 4], q[(i + 2) % 4]);
    final s = c > 0 ? 1 : (c < 0 ? -1 : 0);
    if (s == 0) return false;
    if (sign == 0) {
      sign = s;
    } else if (s != sign) {
      return false;
    }
  }
  return true;
}

/// Bewertung der Seite [p0]–[p1]: Anteil, auf dem die Seite zu [towards]
/// hin deutlich heller ist als die Gegenseite, und die kontrastgewichtete
/// Länge (starke Papierkante zählt mehr als z. B. Holzmaserung) sowie der
/// Median der Helligkeit direkt innen.
(double, double, double) _sideSupport(
  Uint8List b,
  int w,
  int h,
  (double, double) p0,
  (double, double) p1,
  (double, double) towards,
) {
  final dx = p1.$1 - p0.$1;
  final dy = p1.$2 - p0.$2;
  final len = math.sqrt(dx * dx + dy * dy);
  if (len < 8) return (0, 0, 0);
  var nx = -dy / len;
  var ny = dx / len;
  final mx = (p0.$1 + p1.$1) / 2;
  final my = (p0.$2 + p1.$2) / 2;
  // Normale nach außen (weg von [towards]).
  if ((mx - towards.$1) * nx + (my - towards.$2) * ny < 0) {
    nx = -nx;
    ny = -ny;
  }
  const samples = 28;
  const dist = 3.0;
  var hits = 0;
  var contrast = 0.0;
  final insides = <double>[];
  for (var k = 0; k < samples; k++) {
    final t = 0.06 + 0.88 * k / (samples - 1);
    final sx = p0.$1 + dx * t;
    final sy = p0.$2 + dy * t;
    final inside = _sample(b, w, h, sx - nx * dist, sy - ny * dist);
    final outside = _sample(b, w, h, sx + nx * dist, sy + ny * dist);
    if (inside < 0 || outside < 0) continue;
    insides.add(inside);
    final diff = inside - outside;
    if (diff >= 14) hits++;
    contrast += diff.clamp(0, 60) / 60;
  }
  if (insides.isEmpty) return (0, 0, 0);
  insides.sort();
  return (hits / samples, contrast / samples * len, insides[insides.length ~/ 2]);
}

/// Verfeinert jede Seite: entlang der Normalen die stärkste Hell-dunkel-Stufe
/// suchen, durch diese Punkte eine Ausgleichsgerade legen und die Ecken neu
/// schneiden. Bewegt sich eine Ecke unplausibel weit, bleibt sie, wie sie ist.
List<(double, double)> _refine(Uint8List b, int w, int h, List<(double, double)> q) {
  final cx = q.fold(0.0, (s, p) => s + p.$1) / 4;
  final cy = q.fold(0.0, (s, p) => s + p.$2) / 4;
  final lines = <(double, double, double)>[];
  for (var i = 0; i < 4; i++) {
    final p0 = q[i];
    final p1 = q[(i + 1) % 4];
    final dx = p1.$1 - p0.$1;
    final dy = p1.$2 - p0.$2;
    final len = math.sqrt(dx * dx + dy * dy);
    var nx = -dy / len;
    var ny = dx / len;
    if (((p0.$1 + p1.$1) / 2 - cx) * nx + ((p0.$2 + p1.$2) / 2 - cy) * ny < 0) {
      nx = -nx;
      ny = -ny;
    }
    final xs = <double>[];
    final ys = <double>[];
    for (var k = 0; k < 24; k++) {
      final t = 0.1 + 0.8 * k / 23;
      final sx = p0.$1 + dx * t;
      final sy = p0.$2 + dy * t;
      var bestO = 0.0;
      var bestD = 14.0;
      var found = false;
      for (var o = -5.0; o <= 5.0; o += 0.5) {
        final inside = _sample(b, w, h, sx + nx * (o - 1.5), sy + ny * (o - 1.5));
        final outside = _sample(b, w, h, sx + nx * (o + 1.5), sy + ny * (o + 1.5));
        if (inside < 0 || outside < 0) continue;
        if (inside - outside > bestD) {
          bestD = inside - outside;
          bestO = o;
          found = true;
        }
      }
      if (found) {
        xs.add(sx + nx * bestO);
        ys.add(sy + ny * bestO);
      }
    }
    if (xs.length < 8) return q;
    // Ausgleichsgerade (Hauptachse der Punktwolke).
    final mx = xs.reduce((a, c) => a + c) / xs.length;
    final my = ys.reduce((a, c) => a + c) / ys.length;
    var sxx = 0.0;
    var syy = 0.0;
    var sxy = 0.0;
    for (var k = 0; k < xs.length; k++) {
      final ex = xs[k] - mx;
      final ey = ys[k] - my;
      sxx += ex * ex;
      syy += ey * ey;
      sxy += ex * ey;
    }
    final angle = 0.5 * math.atan2(2 * sxy, sxx - syy); // Richtung der Geraden
    final lnx = -math.sin(angle);
    final lny = math.cos(angle);
    lines.add((lnx, lny, mx * lnx + my * lny));
  }
  final out = <(double, double)>[];
  for (var i = 0; i < 4; i++) {
    // Ecke i liegt zwischen Seite i-1 und Seite i.
    final p = _intersect(lines[(i + 3) % 4], lines[i]);
    if (p == null) return q;
    final d = math.sqrt(math.pow(p.$1 - q[i].$1, 2) + math.pow(p.$2 - q[i].$2, 2));
    if (d > 8) return q;
    out.add(p);
  }
  return out;
}

/// Bilinear abgetasteter Wert oder −1 außerhalb des Bildes.
double _sample(Uint8List b, int w, int h, double x, double y) {
  if (x < 0 || y < 0 || x > w - 1.001 || y > h - 1.001) return -1;
  final x0 = x.floor();
  final y0 = y.floor();
  final ax = x - x0;
  final ay = y - y0;
  final i = y0 * w + x0;
  final top = b[i] * (1 - ax) + b[i + 1] * ax;
  final bottom = b[i + w] * (1 - ax) + b[i + w + 1] * ax;
  return top * (1 - ay) + bottom * ay;
}

/// Länge der Seitensignatur ([kSignatureSide]²).
const int kSignatureSide = 48;

/// Kompakter „Fingerabdruck“ einer erkannten Seite: das entzerrte Blatt in
/// 48 × 48 Feldern, hochpassgefiltert (unabhängig von Beleuchtung), leicht
/// weichgezeichnet (tolerant gegen kleine Verschiebungen) und normiert.
/// Ähnlichkeit zweier Signaturen = Skalarprodukt ([signatureSimilarity]).
Float32List pageSignature(GrayImage g, List<double> quad) {
  const s = kSignatureSide;
  final w = g.width;
  final h = g.height;
  final corners = [for (var i = 0; i < 4; i++) (quad[i * 2] * (w - 1), quad[i * 2 + 1] * (h - 1))];
  // Pro Feld 3 × 3 Abtastpunkte mitteln.
  const sub = 3;
  const big = s * sub;
  final hm = homography([
    (0.0, 0.0),
    (big - 1.0, 0.0),
    (big - 1.0, big - 1.0),
    (0.0, big - 1.0),
  ], corners);
  final cells = Float32List(s * s);
  for (var y = 0; y < big; y++) {
    for (var x = 0; x < big; x++) {
      final d = hm[6] * x + hm[7] * y + 1;
      final fx = ((hm[0] * x + hm[1] * y + hm[2]) / d).clamp(0.0, w - 1.001);
      final fy = ((hm[3] * x + hm[4] * y + hm[5]) / d).clamp(0.0, h - 1.001);
      final x0 = fx.floor();
      final y0 = fy.floor();
      final ax = fx - x0;
      final ay = fy - y0;
      final i = y0 * w + x0;
      final top = g.data[i] * (1 - ax) + g.data[i + 1] * ax;
      final bottom = g.data[i + w] * (1 - ax) + g.data[i + w + 1] * ax;
      cells[(y ~/ sub) * s + x ~/ sub] += top * (1 - ay) + bottom * ay;
    }
  }
  // Hochpass: minus großräumiger Mittelwert (Beleuchtung, Schatten).
  final low = _blurFloat(_blurFloat(_blurFloat(cells, s, 4), s, 4), s, 4);
  final hp = Float32List(s * s);
  for (var i = 0; i < hp.length; i++) {
    hp[i] = cells[i] - low[i];
  }
  final sig = _blurFloat(hp, s, 1);
  var mean = 0.0;
  for (final v in sig) {
    mean += v;
  }
  mean /= sig.length;
  var norm = 0.0;
  for (var i = 0; i < sig.length; i++) {
    sig[i] -= mean;
    norm += sig[i] * sig[i];
  }
  norm = math.sqrt(norm);
  if (norm > 1e-6) {
    for (var i = 0; i < sig.length; i++) {
      sig[i] /= norm;
    }
  }
  return sig;
}

/// Ähnlichkeit zweier Signaturen von −1 bis 1 (1 = identisch).
double signatureSimilarity(Float32List a, Float32List b) {
  var dot = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
  }
  return dot;
}

/// Wörter (≥ 3 Buchstaben/Ziffern, klein) für den Textvergleich.
Set<String> wordSet(String text) => RegExp(
  r'[\p{L}\p{N}]{3,}',
  unicode: true,
).allMatches(text.toLowerCase()).map((m) => m.group(0)!).toSet();

/// Fingerabdruck einer aufgenommenen Seite für die Duplikaterkennung.
class PageFingerprint {
  const PageFingerprint(this.signature, [this.words = const {}]);

  final Float32List signature;
  final Set<String> words;
}

/// Entscheidet, ob [a] und [b] dieselbe Seite zeigen.
///
/// Haben beide genug erkannten Text, entscheidet vor allem der Text
/// (Jaccard-Ähnlichkeit der Wortmengen); sonst das Bild.
bool isDuplicate(PageFingerprint a, PageFingerprint b) {
  final sim = signatureSimilarity(a.signature, b.signature);
  if (a.words.length >= 12 && b.words.length >= 12) {
    final inter = a.words.intersection(b.words).length;
    final jaccard = inter / (a.words.length + b.words.length - inter);
    if (jaccard >= 0.5) return true;
    if (jaccard < 0.2) return sim >= 0.97;
  }
  return sim >= kDuplicateImageThreshold;
}

/// Ab dieser Bildähnlichkeit gilt eine Seite ohne Textentscheid als doppelt.
const double kDuplicateImageThreshold = 0.85;

/// Ergebnis der Auswertung eines aufgenommenen Fotos.
class StillAnalysis {
  const StillAnalysis(this.quad, this.signature, this.aspect);

  /// Erkannte Seite (relativ zum EXIF-korrigierten Foto) oder `null`.
  final List<double>? quad;
  final Float32List? signature;

  /// Seitenverhältnis Breite/Höhe des EXIF-korrigierten Fotos.
  final double aspect;
}

/// Erkennt die Seite im Foto [path] und berechnet ihre Signatur. Mit
/// [fallbackQuad] (z. B. aus der Live-Vorschau) wird gearbeitet, wenn im
/// Foto selbst keine Seite gefunden wird. Für `Isolate.run` geeignet.
///
/// Die Live-Ecken gelten nur, wenn das Seitenverhältnis von Vorschau
/// ([fallbackAspect]) und Foto übereinstimmt.
StillAnalysis analyzeStill(String path, {List<double>? fallbackQuad, double? fallbackAspect}) {
  final decoded = img.decodeImage(File(path).readAsBytesSync());
  if (decoded == null) throw const FormatException('Foto nicht lesbar');
  final image = img.bakeOrientation(decoded);
  final g = grayFromImage(image, targetLong: 320, whiteness: true);
  final aspect = image.width / image.height;
  final fallbackOk =
      fallbackQuad != null && fallbackAspect != null && (fallbackAspect - aspect).abs() < 0.03;
  final quad = detectPage(g) ?? (fallbackOk ? fallbackQuad : null);
  return StillAnalysis(quad, quad == null ? null : pageSignature(g, quad), aspect);
}

// --- Hilfsfunktionen ----------------------------------------------------------

Uint8List _boxBlur(Uint8List src, int w, int h) {
  final tmp = Uint16List(w * h);
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      final l = x > 0 ? src[row + x - 1] : src[row + x];
      final r = x < w - 1 ? src[row + x + 1] : src[row + x];
      tmp[row + x] = l + src[row + x] + r;
    }
  }
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final u = y > 0 ? tmp[i - w] : tmp[i];
      final d = y < h - 1 ? tmp[i + w] : tmp[i];
      out[i] = (u + tmp[i] + d) ~/ 9;
    }
  }
  return out;
}

Float32List _blurFloat(Float32List src, int s, int r) {
  final tmp = Float32List(s * s);
  final out = Float32List(s * s);
  for (var y = 0; y < s; y++) {
    for (var x = 0; x < s; x++) {
      var sum = 0.0;
      var c = 0;
      for (var k = math.max(0, x - r); k <= math.min(s - 1, x + r); k++) {
        sum += src[y * s + k];
        c++;
      }
      tmp[y * s + x] = sum / c;
    }
  }
  for (var y = 0; y < s; y++) {
    for (var x = 0; x < s; x++) {
      var sum = 0.0;
      var c = 0;
      for (var k = math.max(0, y - r); k <= math.min(s - 1, y + r); k++) {
        sum += tmp[k * s + x];
        c++;
      }
      out[y * s + x] = sum / c;
    }
  }
  return out;
}

double _cross((double, double) o, (double, double) a, (double, double) b) =>
    (a.$1 - o.$1) * (b.$2 - o.$2) - (a.$2 - o.$2) * (b.$1 - o.$1);

double _polygonArea(List<(double, double)> poly) {
  var a = 0.0;
  for (var i = 0; i < poly.length; i++) {
    final (x1, y1) = poly[i];
    final (x2, y2) = poly[(i + 1) % poly.length];
    a += x1 * y2 - x2 * y1;
  }
  return a.abs() / 2;
}

/// Sortiert im Uhrzeigersinn (Bildkoordinaten), beginnend oben links.
List<(double, double)> _orderCorners(List<(double, double)> q) {
  final cx = q.fold(0.0, (s, p) => s + p.$1) / 4;
  final cy = q.fold(0.0, (s, p) => s + p.$2) / 4;
  final sorted = [...q]
    ..sort((a, b) => math.atan2(a.$2 - cy, a.$1 - cx).compareTo(math.atan2(b.$2 - cy, b.$1 - cx)));
  var start = 0;
  for (var i = 1; i < 4; i++) {
    if (sorted[i].$1 + sorted[i].$2 < sorted[start].$1 + sorted[start].$2) start = i;
  }
  return [for (var i = 0; i < 4; i++) sorted[(start + i) % 4]];
}

bool _anglesPlausible(List<(double, double)> q) {
  for (var i = 0; i < 4; i++) {
    final p = q[i];
    final a = q[(i + 3) % 4];
    final b = q[(i + 1) % 4];
    final v1 = (a.$1 - p.$1, a.$2 - p.$2);
    final v2 = (b.$1 - p.$1, b.$2 - p.$2);
    final l1 = math.sqrt(v1.$1 * v1.$1 + v1.$2 * v1.$2);
    final l2 = math.sqrt(v2.$1 * v2.$1 + v2.$2 * v2.$2);
    if (l1 < 8 || l2 < 8) return false;
    final cos = (v1.$1 * v2.$1 + v1.$2 * v2.$2) / (l1 * l2);
    final deg = math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
    if (deg < 35 || deg > 145) return false;
  }
  return true;
}
