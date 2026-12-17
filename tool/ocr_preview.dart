// ignore_for_file: avoid_print
// Hilfsskript: rendert die OCR-Varianten eines Bildes zur Sichtprüfung.
// dart run tool/ocr_preview.dart <bild> <ausgabeverzeichnis>
import 'package:openscanner/services/image_processing.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  for (final v in OcrVariant.values) {
    final sw = Stopwatch()..start();
    await renderOcrFile(
      src: args[0],
      dst: p.join(args[1], '${v.name}.jpg'),
      rotation: 0,
      variant: v,
    );
    print('${v.name}: ${sw.elapsedMilliseconds} ms');
  }
}
