import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/document.dart';
import 'image_processing.dart';
import 'ocr_service.dart';
import 'page_detector.dart';

/// The best settings found for a page by [planAutoEnhance].
class AutoPlan {
  const AutoPlan({
    required this.crop,
    required this.pageFound,
    required this.rotation,
    required this.filter,
    required this.stats,
  });

  /// Detected page corners, or `null` if the current crop should be kept
  /// (the page already has one, or no page was found).
  final List<double>? crop;
  final bool pageFound;

  /// Absolute rotation in quarter turns; `null` if the orientation could not
  /// be determined (too little text), so the current one should be kept.
  final int? rotation;
  final PageFilter filter;
  final FilterStats stats;
}

/// Finds the best crop, orientation and filter for the original image
/// [src]. An existing [currentCrop] (from the scanner or set by hand) is
/// kept: on device tests a fresh detection was more often worse than better,
/// e.g. it included a second sheet lying underneath.
Future<AutoPlan> planAutoEnhance(String src, {List<double>? currentCrop}) async {
  final (quad, stats) = await Isolate.run(() => _analyze(src, currentCrop));
  final crop = quad ?? currentCrop;
  final filter = chooseAutoFilter(stats, pageFound: quad != null || currentCrop != null);
  int? rotation;
  if (OcrService.isSupported) {
    try {
      rotation = await _detectRotation(src, crop);
    } catch (e) {
      debugPrint('Auto: orientation detection failed: $e');
    }
  }
  debugPrint('Auto: page ${quad != null} rotation $rotation filter ${filter.name} ($stats)');
  return AutoPlan(
    crop: quad,
    pageFound: quad != null,
    rotation: rotation,
    filter: filter,
    stats: stats,
  );
}

(List<double>?, FilterStats) _analyze(String src, List<double>? currentCrop) {
  final decoded = img.decodeImage(File(src).readAsBytesSync());
  if (decoded == null) throw const FormatException('Image not readable');
  final image = img.bakeOrientation(decoded);
  final found = currentCrop != null ? null : detectPageAny([
    () => grayFromImage(image, targetLong: 480, whiteness: true),
    () => grayFromImage(image, targetLong: 480),
  ]);
  var quad = found?.quad;
  if (quad != null) {
    final area = quadArea(quad);
    // Tiny areas are boxes or tables inside an already cropped page; an
    // area close to the whole image means there is nothing to cut off.
    if (area < 0.25 || area > 0.95) quad = null;
  }
  final crop = quad ?? currentCrop;
  final page = crop != null
      ? warpPerspective(image, crop, maxSide: 900)
      : img.copyResize(
          image,
          width: image.width >= image.height ? math.min(900, image.width) : null,
          height: image.height > image.width ? math.min(900, image.height) : null,
        );
  return (quad, measureFilterStats(page));
}

/// Area of a relative quad (0–1 coordinates) as a share of the image.
double quadArea(List<double> q) {
  var a = 0.0;
  for (var i = 0; i < 4; i++) {
    final j = (i + 1) % 4;
    a += q[i * 2] * q[j * 2 + 1] - q[j * 2] * q[i * 2 + 1];
  }
  return a.abs() / 2;
}

/// Determines the upright orientation from the angle of the recognized text
/// lines.
/// Returns `null` if there is too little text.
Future<int?> _detectRotation(String src, List<double>? crop) async {
  final tmp = await getTemporaryDirectory();
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  Future<RecognizedText> read() async {
    final file = File(p.join(tmp.path, 'auto_${DateTime.now().microsecondsSinceEpoch}.jpg'));
    try {
      await renderOcrFile(
        src: src,
        dst: file.path,
        rotation: 0,
        crop: crop,
        variant: OcrVariant.normalized,
      );
      return await recognizer.processImage(InputImage.fromFilePath(file.path));
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  try {
    final upright = await read();
    final votes = List<double>.filled(4, 0);
    for (final block in upright.blocks) {
      for (final line in block.lines) {
        final chars = line.text.replaceAll(RegExp(r'\s'), '').length;
        final angle = line.angle ?? 0;
        votes[((angle / 90).round() % 4 + 4) % 4] += chars;
      }
    }
    final total = votes.reduce((a, b) => a + b);
    debugPrint('Auto: line angle votes $votes');
    if (total < 20) return null;
    var turn = 0;
    for (var k = 1; k < 4; k++) {
      if (votes[k] > votes[turn]) turn = k;
    }
    // Lines rotated by k quarter turns clockwise are straightened by
    // turning the page back. ML Kit reports upside-down lines as ~180°, so
    // a half turn needs no extra check (verified on device for 0/90/180°).
    final rotation = (4 - turn) % 4;
    return rotation;
  } finally {
    await recognizer.close();
  }
}
