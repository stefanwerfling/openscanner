// ignore_for_file: avoid_print
// Helper script: renders the OCR variants of an image for visual inspection.
// dart run tool/ocr_preview.dart <image> <output_dir>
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
