import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/ocr.dart';
import 'image_processing.dart';

/// A page for text recognition: unedited original plus rotation and crop.
class OcrInput {
  const OcrInput(this.path, this.rotation, [this.crop]);
  final String path;
  final int rotation;
  final List<double>? crop;
}

/// On-device text recognition (OCR), no cloud.
///
/// Each page is recognized in several preprocessed variants (original,
/// lighting normalized, lines removed). The variant with the highest score
/// of character count × confidence wins.
class OcrService {
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Recognizes the text of each page. [onProgress] reports finished and
  /// total recognition passes.
  static Future<List<PageOcr>> recognize(
    List<OcrInput> pages, {
    void Function(int done, int total)? onProgress,
  }) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final tmp = await getTemporaryDirectory();
    final total = pages.length * OcrVariant.values.length;
    var done = 0;
    final results = <PageOcr>[];
    try {
      for (var i = 0; i < pages.length; i++) {
        PageOcr? best;
        var bestScore = -1.0;
        Object? lastError;
        for (final variant in OcrVariant.values) {
          final file = File(p.join(tmp.path, 'ocr_${i}_${variant.name}.jpg'));
          try {
            final (w, h) = await renderOcrFile(
              src: pages[i].path,
              dst: file.path,
              rotation: pages[i].rotation,
              crop: pages[i].crop,
              variant: variant,
            );
            final result = await recognizer.processImage(InputImage.fromFilePath(file.path));
            final s = score(result);
            debugPrint('OCR page ${i + 1} ${variant.name}: score ${s.toStringAsFixed(1)}');
            if (s > bestScore) {
              bestScore = s;
              best = toPageOcr(result, w, h);
            }
          } catch (e) {
            debugPrint('OCR variant ${variant.name} failed: $e');
            lastError = e;
          } finally {
            if (await file.exists()) await file.delete();
          }
          onProgress?.call(++done, total);
        }
        // If every variant failed, the recognizer itself is broken: report
        // it instead of returning (and storing) an empty text.
        if (best == null && lastError != null) throw lastError;
        results.add(best ?? const PageOcr(text: '', lines: []));
      }
      return results;
    } finally {
      await recognizer.close();
    }
  }

  /// Joins the texts of several pages into one text; [pageHeader] returns
  /// the separator line for a page number.
  static String joinPages(List<String> texts, String Function(int page) pageHeader) {
    if (texts.length == 1) return texts.single;
    return [for (var i = 0; i < texts.length; i++) '${pageHeader(i + 1)}\n${texts[i]}']
        .join('\n\n')
        .trim();
  }

  static PageOcr toPageOcr(RecognizedText result, int w, int h) => PageOcr(
    text: formatText(result),
    lines: [
      for (final block in result.blocks)
        for (final line in block.lines)
          OcrLine(
            text: line.text,
            left: line.boundingBox.left / w,
            top: line.boundingBox.top / h,
            width: line.boundingBox.width / w,
            height: line.boundingBox.height / h,
          ),
    ],
  );

  /// Score: number of recognized letters/digits, weighted by the confidence
  /// of each line (iOS provides no confidence → 0.5).
  static double score(RecognizedText result) {
    var total = 0.0;
    for (final block in result.blocks) {
      for (final line in block.lines) {
        final chars = RegExp(r'[\p{L}\p{N}]', unicode: true).allMatches(line.text).length;
        final conf = line.confidence ?? 0.5;
        total += chars * conf * conf;
      }
    }
    return total;
  }

  /// Blocks from top to bottom (left to right at the same height),
  /// separated by blank lines.
  static String formatText(RecognizedText result) {
    final blocks = [...result.blocks]
      ..sort((a, b) {
        final dy = a.boundingBox.top - b.boundingBox.top;
        if (dy.abs() > a.boundingBox.height / 2) return dy.sign.toInt();
        return (a.boundingBox.left - b.boundingBox.left).sign.toInt();
      });
    return blocks.map((b) => b.lines.map((l) => l.text).join('\n')).join('\n\n').trim();
  }
}
