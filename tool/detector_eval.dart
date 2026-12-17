// ignore_for_file: avoid_print
// Kalibrierung der Seitenerkennung mit synthetischen Szenen:
// dart run tool/detector_eval.dart [ausgabeordner]
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:openscanner/services/image_processing.dart';
import 'package:openscanner/services/page_detector.dart';

const words = [
  'Rechnung',
  'Betrag',
  'Datum',
  'Kunde',
  'Vertrag',
  'Seite',
  'Summe',
  'Euro',
  'Anschrift',
  'Konto',
  'Bitte',
  'zahlen',
  'innerhalb',
  'Tagen',
  'Hinweis',
  'Bestellung',
  'Lieferung',
  'Artikel',
  'Menge',
  'Preis',
  'Steuer',
  'gesamt',
  'Kontakt',
  'Telefon',
];

img.Image makePage(int seed) {
  final r = math.Random(seed);
  final page = img.Image(width: 620, height: 877)..clear(img.ColorRgb8(250, 250, 245));
  for (var y = 60; y < 820; y += 34) {
    var x = 50;
    if (r.nextDouble() < 0.15) continue; // Leerzeile
    while (x < 520) {
      final w = words[r.nextInt(words.length)];
      img.drawString(page, w, font: img.arial24, x: x, y: y, color: img.ColorRgb8(20, 20, 20));
      x += w.length * 13 + 14;
    }
  }
  return page;
}

/// Setzt [page] perspektivisch in eine Szene; [quad] relativ.
img.Image scene(
  img.Image page,
  List<double> quad, {
  int w = 900,
  int h = 1200,
  int seed = 0,
  double light = 1.0,
}) {
  final r = math.Random(seed);
  final out = img.Image(width: w, height: h);
  final pts = [for (var i = 0; i < 4; i++) (quad[i * 2] * (w - 1), quad[i * 2 + 1] * (h - 1))];
  final hm = homography(pts, [
    (0.0, 0.0),
    (page.width - 1.0, 0.0),
    (page.width - 1.0, page.height - 1.0),
    (0.0, page.height - 1.0),
  ]);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final d = hm[6] * x + hm[7] * y + 1;
      final u = (hm[0] * x + hm[1] * y + hm[2]) / d;
      final v = (hm[3] * x + hm[4] * y + hm[5]) / d;
      final shade = light * (0.75 + 0.25 * x / w) * (0.85 + 0.15 * y / h);
      num R, G, B;
      if (u >= 0 && v >= 0 && u < page.width - 1 && v < page.height - 1) {
        final p = page.getPixel(u.toInt(), v.toInt());
        R = p.r * shade;
        G = p.g * shade;
        B = p.b * shade;
      } else {
        // Holztisch-artiger Hintergrund
        final t = 90 + 25 * math.sin(x / 17 + y / 90) + r.nextInt(12);
        R = t * 0.9;
        G = t * 0.65;
        B = t * 0.45;
      }
      final n = r.nextInt(14) - 7;
      out.setPixelRgb(x, y, (R + n).clamp(0, 255), (G + n).clamp(0, 255), (B + n).clamp(0, 255));
    }
  }
  return out;
}

double maxCornerErr(List<double> a, List<double> b) {
  var m = 0.0;
  for (var i = 0; i < 8; i++) {
    m = math.max(m, (a[i] - b[i]).abs());
  }
  return m;
}

void main(List<String> args) {
  final outDir = args.isNotEmpty ? Directory(args.first) : null;
  outDir?.createSync(recursive: true);
  final quads = [
    [0.15, 0.12, 0.85, 0.15, 0.88, 0.88, 0.12, 0.85],
    [0.20, 0.18, 0.80, 0.10, 0.90, 0.82, 0.18, 0.92],
    [0.10, 0.20, 0.75, 0.12, 0.92, 0.80, 0.25, 0.94],
    [0.25, 0.25, 0.70, 0.27, 0.72, 0.72, 0.23, 0.70],
  ];
  final pages = [for (var s = 1; s <= 4; s++) makePage(s)];
  final sigs = <String, PageFingerprint>{};
  for (var p = 0; p < pages.length; p++) {
    for (var q = 0; q < quads.length; q++) {
      final sc = scene(pages[p], quads[q], seed: p * 10 + q, light: q.isEven ? 1.0 : 0.8);
      if (outDir != null && q < 2) {
        File('${outDir.path}/scene_p${p}_q$q.jpg').writeAsBytesSync(img.encodeJpg(sc));
      }
      final live = grayFromImage(sc, targetLong: 240);
      final still = grayFromImage(sc);
      final sw = Stopwatch()..start();
      final dLive = detectPage(live);
      final tLive = sw.elapsedMilliseconds;
      final dStill = detectPage(still);
      final errLive = dLive == null ? double.nan : maxCornerErr(dLive, quads[q]);
      final errStill = dStill == null ? double.nan : maxCornerErr(dStill, quads[q]);
      print(
        'Seite $p Lage $q: live ${errLive.toStringAsFixed(3)} (${tLive}ms) '
        'foto ${errStill.toStringAsFixed(3)}',
      );
      if (dStill != null) sigs['$p/$q'] = PageFingerprint(pageSignature(still, dStill));
    }
  }
  final same = <double>[];
  final diff = <double>[];
  final keys = sigs.keys.toList();
  for (var i = 0; i < keys.length; i++) {
    for (var j = i + 1; j < keys.length; j++) {
      final s = signatureSimilarity(sigs[keys[i]]!.signature, sigs[keys[j]]!.signature);
      (keys[i].split('/')[0] == keys[j].split('/')[0] ? same : diff).add(s);
    }
  }
  String stats(List<double> l) => l.isEmpty
      ? '-'
      : 'min ${l.reduce(math.min).toStringAsFixed(3)} max ${l.reduce(math.max).toStringAsFixed(3)}';
  print('Gleiche Seite: ${stats(same)}');
  print('Andere Seite:  ${stats(diff)}');
  // Leere Szene / reiner Hintergrund
  final empty = scene(img.Image(width: 2, height: 2), [
    0,
    0,
    0.001,
    0,
    0.001,
    0.001,
    0,
    0.001,
  ], seed: 99);
  print('Leere Szene erkannt: ${detectPage(grayFromImage(empty, targetLong: 240)) != null}');
}
