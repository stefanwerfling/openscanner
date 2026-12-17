import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:openscanner/models/document.dart';
import 'package:openscanner/models/ocr.dart';
import 'package:openscanner/services/document_store.dart';
import 'package:openscanner/services/export_service.dart';
import 'package:openscanner/services/image_processing.dart';
import 'package:path/path.dart' as p;

/// Simuliertes Dokumentfoto: Papier mit Helligkeitsverlauf (Schatten)
/// und einem dunklen "Textbalken" in der Mitte.
img.Image _fakeScan({int w = 300, int h = 400}) {
  final image = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final paper = 140 + (100 * x / w).round(); // links dunkler (Schatten)
      final isText = y > 190 && y < 210 && x > 40 && x < 260;
      final v = isText ? paper ~/ 4 : paper;
      image.setPixelRgb(x, y, v, v, v);
    }
  }
  return image;
}

void main() {
  test('Dokument-Modell übersteht JSON-Roundtrip', () {
    final doc = ScanDocument(
      id: 'd1',
      name: 'Rechnung',
      createdAt: DateTime(2026, 1, 2, 3, 4),
      updatedAt: DateTime(2026, 1, 2, 3, 5),
      pages: [
        ScanPage(
          id: 'p1',
          originalFile: 'a.jpg',
          renderedFile: 'b.jpg',
          filter: PageFilter.blackWhite,
          rotation: 3,
        ),
      ],
    );
    final copy = ScanDocument.fromJson(doc.toJson());
    expect(copy.name, 'Rechnung');
    expect(copy.pages.single.filter, PageFilter.blackWhite);
    expect(copy.pages.single.rotation, 3);
    expect(copy.updatedAt, doc.updatedAt);
  });

  test('Schwarzweiß-Filter entfernt Schatten und erhält Text', () {
    final out = applyFilter(_fakeScan(), PageFilter.blackWhite);
    // Papier im Schatten (links) und im Licht (rechts) wird weiß.
    expect(out.getPixel(20, 50).r, 255);
    expect(out.getPixel(280, 50).r, 255);
    // Text bleibt schwarz.
    expect(out.getPixel(60, 200).r, 0);
    expect(out.getPixel(240, 200).r, 0);
  });

  test('Verbessert-Filter hellt Papier auf und dunkelt Text ab', () {
    final src = _fakeScan();
    final out = applyFilter(src, PageFilter.enhanced);
    expect(out.getPixel(20, 50).r, greaterThan(240));
    expect(out.getPixel(60, 200).r, lessThan(src.getPixel(60, 200).r));
  });

  test('Store legt Dokument an, dreht Seite und exportiert PDF', () async {
    final tmp = await Directory.systemTemp.createTemp('openscanner_test');
    addTearDown(() => tmp.delete(recursive: true));

    final srcPath = p.join(tmp.path, 'input.jpg');
    File(srcPath).writeAsBytesSync(img.encodeJpg(_fakeScan()));

    final store = DocumentStore(root: Directory(p.join(tmp.path, 'store')));
    await store.init();
    final (doc, stats) = await store.createDocument([srcPath, p.join(tmp.path, 'missing.jpg')]);
    expect(stats.added, 1);
    expect(stats.failed, 1);
    expect(doc.pages, hasLength(1));

    final page = doc.pages.single;
    await store.updatePage(doc, page, filter: PageFilter.grayscale, rotation: 1);
    final rendered = img.decodeJpg(store.pageFile(doc, page).readAsBytesSync())!;
    expect(rendered.width, 400); // gedreht: Breite und Höhe vertauscht
    expect(rendered.height, 300);

    // Neu laden aus index.json.
    final reloaded = DocumentStore(root: Directory(p.join(tmp.path, 'store')));
    await reloaded.init();
    expect(reloaded.documents.single.pages.single.filter, PageFilter.grayscale);

    // Texterkennung speichern; Zuschnitt verwirft sie wieder.
    await store.saveOcr(
      doc,
      page,
      const PageOcr(
        text: 'Rechnung Nr. 42',
        lines: [
          OcrLine(text: 'Rechnung Nr. 42 – Müller', left: 0.1, top: 0.1, width: 0.5, height: 0.05),
        ],
      ),
    );
    expect(page.ocrText, 'Rechnung Nr. 42');
    expect((await store.loadOcr(doc, page))!.lines.single.text, startsWith('Rechnung'));

    final pdfPath = p.join(tmp.path, 'out.pdf');
    final ocr = await store.loadOcr(doc, page);
    await ExportService.writePdf(
      [PdfPageInput(store.pageFile(doc, page).path, ocr!.lines)],
      pdfPath,
      doc.name,
    );
    final header = String.fromCharCodes(File(pdfPath).readAsBytesSync().take(5));
    expect(header, '%PDF-');

    await store.updatePage(doc, page, crop: [0.1, 0.1, 0.9, 0.1, 0.9, 0.9, 0.1, 0.9]);
    expect(page.ocrText, isNull, reason: 'Zuschnitt ändert die Geometrie');
    expect(page.crop, hasLength(8));
    // Filterwechsel behält Zuschnitt.
    await store.updatePage(doc, page, filter: PageFilter.original);
    expect(page.crop, hasLength(8));
    await store.updatePage(doc, page, clearCrop: true);
    expect(page.crop, isNull);

    await store.deleteDocument(doc);
    expect(Directory(store.docDir(doc)).existsSync(), isFalse);
  });

  test('OCR-Aufbereitung entfernt Heftlinien, aber nicht die Schrift', () {
    const w = 1200, h = 800;
    final image = img.Image(width: w, height: h);
    img.fill(image, color: img.ColorRgb8(235, 235, 230));
    // Leicht schräge, 3 px dicke Heftlinien alle 80 px.
    for (var base = 60; base < h - 30; base += 80) {
      for (var x = 0; x < w; x++) {
        final y0 = base + x * 20 ~/ w;
        for (var t = 0; t < 3; t++) {
          image.setPixelRgb(x, y0 + t, 90, 90, 140);
        }
      }
    }
    // "Schrift": dicker Block, der auf der Linie bei y≈140 sitzt.
    img.fillRect(image, x1: 300, y1: 100, x2: 420, y2: 143, color: img.ColorRgb8(20, 20, 20));

    final out = prepareForOcr(image);
    // Linie fernab der Schrift ist weg.
    expect(out.getPixel(900, 60 + 900 * 20 ~/ w + 1).r, greaterThan(200));
    // Schrift bleibt dunkel, auch am unteren Rand, wo sie die Linie berührt.
    expect(out.getPixel(360, 120).r, lessThan(60));
    expect(out.getPixel(360, 142).r, lessThan(60));
  });

  test('Perspektivkorrektur bildet das Viereck auf ein Rechteck ab', () {
    // 400×400 grau, darin ein rotes Rechteck (100,100)-(300,200).
    final image = img.Image(width: 400, height: 400);
    img.fill(image, color: img.ColorRgb8(128, 128, 128));
    img.fillRect(image, x1: 100, y1: 100, x2: 300, y2: 200, color: img.ColorRgb8(255, 0, 0));
    double n(int v) => v / 399;
    final out = warpPerspective(image, [
      n(100),
      n(100),
      n(300),
      n(100),
      n(300),
      n(200),
      n(100),
      n(200),
    ]);
    expect(out.width, closeTo(200, 2));
    expect(out.height, closeTo(100, 2));
    // Das Ergebnis ist vollständig rot.
    for (final (x, y) in [
      (2, 2),
      (out.width - 3, 2),
      (out.width ~/ 2, out.height ~/ 2),
      (2, out.height - 3),
    ]) {
      expect(out.getPixel(x, y).r, greaterThan(240));
      expect(out.getPixel(x, y).g, lessThan(20));
    }
  });

  test('Perspektivkorrektur richtet ein schräges Viereck gerade', () {
    // Weißes Bild mit schwarzem Trapez (perspektivisch verzerrtes Rechteck).
    final image = img.Image(width: 500, height: 500);
    img.fill(image, color: img.ColorRgb8(255, 255, 255));
    final quad = [(150.0, 100.0), (350.0, 100.0), (450.0, 400.0), (50.0, 400.0)];
    img.fillPolygon(
      image,
      vertices: [for (final (x, y) in quad) img.Point(x, y)],
      color: img.ColorRgb8(0, 0, 0),
    );
    final out = warpPerspective(image, [
      for (final (x, y) in quad) ...[x / 499, y / 499],
    ]);
    // Innen überall schwarz, auch in den Ecken (dort wäre bei falscher
    // Abbildung weißer Hintergrund zu sehen).
    final m = 4;
    for (final (x, y) in [
      (m, m),
      (out.width - m, m),
      (out.width - m, out.height - m),
      (m, out.height - m),
    ]) {
      expect(out.getPixel(x, y).r, lessThan(60), reason: 'Ecke ($x, $y)');
    }
  });
}
