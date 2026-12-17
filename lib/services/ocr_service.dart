import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/ocr.dart';
import 'image_processing.dart';

/// Eine Seite für die Texterkennung: unbearbeitetes Original plus Drehung.
class OcrInput {
  const OcrInput(this.path, this.rotation, [this.crop]);
  final String path;
  final int rotation;
  final List<double>? crop;
}

/// Texterkennung (OCR) direkt auf dem Gerät, ohne Cloud.
///
/// Jede Seite wird in mehreren aufbereiteten Varianten erkannt (Original,
/// Beleuchtung ausgeglichen, Linien entfernt). Übernommen wird die Variante
/// mit der höchsten Bewertung aus Zeichenanzahl × Konfidenz.
class OcrService {
  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  /// Erkennt den Text jeder Seite. [onProgress] meldet erledigte und
  /// gesamte Erkennungsdurchläufe.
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
            debugPrint('OCR Seite ${i + 1} ${variant.name}: Score ${s.toStringAsFixed(1)}');
            if (s > bestScore) {
              bestScore = s;
              best = toPageOcr(result, w, h);
            }
          } catch (e) {
            debugPrint('OCR-Variante ${variant.name} fehlgeschlagen: $e');
          } finally {
            if (await file.exists()) await file.delete();
          }
          onProgress?.call(++done, total);
        }
        results.add(best ?? const PageOcr(text: '', lines: []));
      }
      return results;
    } finally {
      await recognizer.close();
    }
  }

  /// Fügt die Texte mehrerer Seiten zu einem Text zusammen.
  static String joinPages(List<String> texts) {
    if (texts.length == 1) return texts.single;
    return [for (var i = 0; i < texts.length; i++) '--- Seite ${i + 1} ---\n${texts[i]}']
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

  /// Bewertung: Anzahl erkannter Buchstaben/Ziffern, gewichtet mit der
  /// Konfidenz jeder Zeile (iOS liefert keine Konfidenz → 0,5).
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

  /// Blöcke von oben nach unten (bei gleicher Höhe links nach rechts),
  /// durch Leerzeilen getrennt.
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
