import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:openscanner/models/document.dart';
import 'package:openscanner/services/auto_enhance.dart';
import 'package:openscanner/services/image_processing.dart';

/// White page with black text lines and a soft shadow from the left.
img.Image textPage({bool logo = false, bool photo = false}) {
  final page = img.Image(width: 600, height: 840);
  for (var y = 0; y < page.height; y++) {
    for (var x = 0; x < page.width; x++) {
      final shade = (200 + 45 * x / page.width).round(); // uneven lighting
      page.setPixelRgb(x, y, shade, shade, shade - 5);
    }
  }
  for (var line = 0; line < 22; line++) {
    final y = 120 + line * 30;
    img.fillRect(
      page,
      x1: 60,
      y1: y,
      x2: 60 + 300 + (line * 37) % 180,
      y2: y + 7,
      color: img.ColorRgb8(25, 25, 25),
    );
  }
  if (logo) {
    img.fillCircle(page, x: 500, y: 70, radius: 45, color: img.ColorRgb8(200, 30, 40));
  }
  if (photo) {
    for (var y = 400; y < 700; y++) {
      for (var x = 60; x < 540; x++) {
        final v = 60 + ((x * 3 + y * 2) % 140);
        page.setPixelRgb(x, y, v, v, v);
      }
    }
  }
  return page;
}

void main() {
  test('clean text page → black & white', () {
    final s = measureFilterStats(textPage());
    expect(chooseAutoFilter(s, pageFound: true), PageFilter.blackWhite, reason: '$s');
  });

  test('colored logo → enhanced (keeps the color)', () {
    final s = measureFilterStats(textPage(logo: true));
    expect(chooseAutoFilter(s, pageFound: true), PageFilter.enhanced, reason: '$s');
  });

  test('page with a picture → enhanced', () {
    final s = measureFilterStats(textPage(photo: true));
    expect(chooseAutoFilter(s, pageFound: true), PageFilter.enhanced, reason: '$s');
  });

  test('a photo without a page stays original', () {
    final photo = img.Image(width: 400, height: 300);
    for (var y = 0; y < 300; y++) {
      for (var x = 0; x < 400; x++) {
        photo.setPixelRgb(x, y, 90 + (x ~/ 4) % 100, 110 + (y ~/ 3) % 90, 100);
      }
    }
    final s = measureFilterStats(photo);
    expect(chooseAutoFilter(s, pageFound: false), PageFilter.original, reason: '$s');
  });

  test('quad area', () {
    expect(quadArea([0, 0, 1, 0, 1, 1, 0, 1]), closeTo(1, 1e-9));
    expect(quadArea([0.25, 0.25, 0.75, 0.25, 0.75, 0.75, 0.25, 0.75]), closeTo(0.25, 1e-9));
  });
}
