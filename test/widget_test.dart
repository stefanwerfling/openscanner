import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:openscanner/l10n/l10n.dart';
import 'package:openscanner/models/document.dart';
import 'package:openscanner/models/ocr.dart';
import 'package:openscanner/services/document_store.dart';
import 'package:openscanner/services/export_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:openscanner/services/ai_ocr_service.dart';
import 'package:openscanner/services/image_processing.dart';
import 'package:openscanner/services/ocr_service.dart';
import 'package:openscanner/services/page_detector.dart';
import 'package:openscanner/services/pdf_encryption.dart';
import 'package:openscanner/services/steady_tracker.dart';
import 'package:openscanner/widgets/common.dart';
import 'package:path/path.dart' as p;

/// Simulated document photo: paper with a brightness gradient (shadow)
/// and a dark "text bar" in the middle.
img.Image _fakeScan({int w = 300, int h = 400}) {
  final image = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final paper = 140 + (100 * x / w).round(); // darker on the left (shadow)
      final isText = y > 190 && y < 210 && x > 40 && x < 260;
      final v = isText ? paper ~/ 4 : paper;
      image.setPixelRgb(x, y, v, v, v);
    }
  }
  return image;
}

void main() {
  test('English and German translations with plurals', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final de = lookupAppLocalizations(const Locale('de'));
    expect(en.documentCount(1), '1 document');
    expect(en.documentCount(3), '3 documents');
    expect(de.documentCount(1), '1 Dokument');
    expect(de.documentCount(3), '3 Dokumente');
    expect(PageFilter.blackWhite.label(en), 'Black & white');
    expect(PageFilter.blackWhite.label(de), 'Schwarzweiß');
    expect(
      OcrService.joinPages(['a', 'b'], de.pageHeader),
      '--- Seite 1 ---\na\n\n--- Seite 2 ---\nb',
    );
  });

  testWidgets('relative dates in English and German', (tester) async {
    final now = DateTime(2026, 12, 18, 15);
    final dates = {
      'today': DateTime(2026, 12, 18, 11, 30),
      'yesterday': DateTime(2026, 12, 17, 9, 5),
      'older': DateTime(2026, 3, 2, 8),
    };
    Future<Map<String, String>> format(String lang) async {
      late Map<String, String> out;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('de')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) {
              out = dates.map((k, v) => MapEntry(k, formatDate(context, v, now: now)));
              return const SizedBox();
            },
          ),
        ),
      );
      return out;
    }

    final de = await format('de');
    expect(de['today'], 'Heute, 11:30');
    expect(de['yesterday'], 'Gestern, 09:05');
    expect(de['older'], '2. März 2026');
    final en = await format('en');
    expect(en['today'], matches(RegExp(r'^Today, 11:30\sAM$')));
    expect(en['yesterday'], matches(RegExp(r'^Yesterday, 9:05\sAM$')));
    expect(en['older'], 'Mar 2, 2026');
  });

  test('document model survives a JSON round trip', () {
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

  test('black & white filter removes shadows and keeps text', () {
    final out = applyFilter(_fakeScan(), PageFilter.blackWhite);
    // Paper in the shadow (left) and in the light (right) turns white.
    expect(out.getPixel(20, 50).r, 255);
    expect(out.getPixel(280, 50).r, 255);
    // Text stays black.
    expect(out.getPixel(60, 200).r, 0);
    expect(out.getPixel(240, 200).r, 0);
  });

  test('enhanced filter brightens paper and darkens text', () {
    final src = _fakeScan();
    final out = applyFilter(src, PageFilter.enhanced);
    expect(out.getPixel(20, 50).r, greaterThan(240));
    expect(out.getPixel(60, 200).r, lessThan(src.getPixel(60, 200).r));
  });

  test('store creates a document, rotates a page and exports a PDF', () async {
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
    expect(rendered.width, 400); // rotated: width and height swapped
    expect(rendered.height, 300);

    // Reload from index.json.
    final reloaded = DocumentStore(root: Directory(p.join(tmp.path, 'store')));
    await reloaded.init();
    expect(reloaded.documents.single.pages.single.filter, PageFilter.grayscale);

    // Store text recognition; cropping discards it again.
    await store.saveOcr(
      doc,
      page,
      const PageOcr(
        text: 'Invoice No. 42',
        lines: [
          OcrLine(text: 'Invoice No. 42 – Müller', left: 0.1, top: 0.1, width: 0.5, height: 0.05),
        ],
      ),
    );
    expect(page.ocrText, 'Invoice No. 42');
    expect((await store.loadOcr(doc, page))!.lines.single.text, startsWith('Invoice'));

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
    expect(page.ocrText, isNull, reason: 'cropping changes the geometry');
    expect(page.crop, hasLength(8));
    // Changing the filter keeps the crop.
    await store.updatePage(doc, page, filter: PageFilter.original);
    expect(page.crop, hasLength(8));
    await store.updatePage(doc, page, clearCrop: true);
    expect(page.crop, isNull);

    await store.deleteDocument(doc);
    expect(Directory(store.docDir(doc)).existsSync(), isFalse);
  });

  test('OCR preprocessing removes ruled lines but not the text', () {
    const w = 1200, h = 800;
    final image = img.Image(width: w, height: h);
    img.fill(image, color: img.ColorRgb8(235, 235, 230));
    // Slightly slanted, 3 px thick ruled lines every 80 px.
    for (var base = 60; base < h - 30; base += 80) {
      for (var x = 0; x < w; x++) {
        final y0 = base + x * 20 ~/ w;
        for (var t = 0; t < 3; t++) {
          image.setPixelRgb(x, y0 + t, 90, 90, 140);
        }
      }
    }
    // "Text": a thick block sitting on the line at y≈140.
    img.fillRect(image, x1: 300, y1: 100, x2: 420, y2: 143, color: img.ColorRgb8(20, 20, 20));

    final out = prepareForOcr(image);
    // A line far away from the text is gone.
    expect(out.getPixel(900, 60 + 900 * 20 ~/ w + 1).r, greaterThan(200));
    // Text stays dark, also at the bottom edge where it touches the line.
    expect(out.getPixel(360, 120).r, lessThan(60));
    expect(out.getPixel(360, 142).r, lessThan(60));
  });

  test('perspective correction maps the quad onto a rectangle', () {
    // 400×400 gray with a red rectangle (100,100)-(300,200).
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
    // The result is completely red.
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

  test('perspective correction straightens a slanted quad', () {
    // White image with a black trapezoid (rectangle distorted by perspective).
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
    // Black everywhere inside, also in the corners (with a wrong mapping the
    // white background would show there).
    final m = 4;
    for (final (x, y) in [
      (m, m),
      (out.width - m, m),
      (out.width - m, out.height - m),
      (m, out.height - m),
    ]) {
      expect(out.getPixel(x, y).r, lessThan(60), reason: 'corner ($x, $y)');
    }
  });

  test('folders: create, move, reload, delete', () async {
    final tmp = await Directory.systemTemp.createTemp('openscanner_folders');
    addTearDown(() => tmp.delete(recursive: true));
    final srcPath = p.join(tmp.path, 'input.jpg');
    File(srcPath).writeAsBytesSync(img.encodeJpg(_fakeScan(w: 60, h: 80)));
    final root = Directory(p.join(tmp.path, 'store'));

    final store = DocumentStore(root: root);
    await store.init();
    final folder = await store.createFolder('Rechnungen');
    final (inFolder, _) = await store.createDocument([srcPath], folderId: folder.id);
    final (atRoot, _) = await store.createDocument([srcPath]);
    expect(store.documentsIn(folder.id), [inFolder]);
    expect(store.documentsIn(null), [atRoot]);

    await store.moveDocument(atRoot, folder.id);
    final reloaded = DocumentStore(root: root);
    await reloaded.init();
    expect(reloaded.folders.single.name, 'Rechnungen');
    expect(reloaded.documentsIn(folder.id), hasLength(2));

    await reloaded.deleteFolder(reloaded.folders.single);
    expect(reloaded.folders, isEmpty);
    expect(reloaded.documentsIn(null), hasLength(2), reason: 'documents are kept');
  });

  test('signature is composited, survives a filter change and can be removed', () async {
    final tmp = await Directory.systemTemp.createTemp('openscanner_sign');
    addTearDown(() => tmp.delete(recursive: true));
    // White page 400×400.
    final srcPath = p.join(tmp.path, 'page.jpg');
    File(srcPath).writeAsBytesSync(
      img.encodeJpg(img.Image(width: 400, height: 400)..clear(img.ColorRgb8(255, 255, 255))),
    );
    // "Signature": 100×50, transparent on the left, black on the right.
    final sig = img.Image(width: 100, height: 50, numChannels: 4);
    img.fillRect(sig, x1: 50, y1: 0, x2: 99, y2: 49, color: img.ColorRgba8(0, 0, 0, 255));
    final store = DocumentStore(root: Directory(p.join(tmp.path, 'store')));
    await store.init();
    final sigFile = await store.saveSignature(img.encodePng(sig));
    expect(await store.signatures(), hasLength(1));

    final (doc, _) = await store.createDocument([srcPath]);
    final page = doc.pages.single;
    // Half the page width at (0.25, 0.5): covers x 100–300, y 200–300.
    await store.addStamp(doc, page, sigFile, x: 0.25, y: 0.5, width: 0.5);
    img.Image rendered() => img.decodeJpg(store.pageFile(doc, page).readAsBytesSync())!;
    var out = rendered();
    expect(out.getPixel(150, 250).r, greaterThan(230), reason: 'transparent part');
    expect(out.getPixel(250, 250).r, lessThan(40), reason: 'black part');
    expect(out.getPixel(250, 150).r, greaterThan(230), reason: 'outside');

    await store.updatePage(doc, page, filter: PageFilter.grayscale);
    expect(rendered().getPixel(250, 250).r, lessThan(40), reason: 'stays after a filter change');

    await store.clearStamps(doc, page);
    expect(rendered().getPixel(250, 250).r, greaterThan(230));
    expect(page.stamps, isEmpty);
  });

  test('ID card mode places cards at original size on A4', () async {
    final tmp = await Directory.systemTemp.createTemp('openscanner_id');
    addTearDown(() => tmp.delete(recursive: true));
    // Front in landscape (red), back scanned in portrait (blue).
    final front = p.join(tmp.path, 'front.png');
    final back = p.join(tmp.path, 'back.png');
    File(front).writeAsBytesSync(
      img.encodePng(img.Image(width: 856, height: 540)..clear(img.ColorRgb8(220, 0, 0))),
    );
    File(back).writeAsBytesSync(
      img.encodePng(img.Image(width: 540, height: 856)..clear(img.ColorRgb8(0, 0, 220))),
    );
    final out = p.join(tmp.path, 'page.jpg');
    await composeIdCardPage([front, back], out);
    final page = img.decodeJpg(File(out).readAsBytesSync())!;
    expect((page.width, page.height), (kA4Width, kA4Height));

    // Measure the red area of the front: width must equal 85.6 mm.
    const pxPerMm = kA4Width / 210.0;
    final row = (35 + 27) * pxPerMm ~/ 1; // middle of the first card
    final redXs = [
      for (var x = 0; x < page.width; x++)
        if (page.getPixel(x, row).r > 150 && page.getPixel(x, row).b < 100) x,
    ];
    final widthMm = (redXs.last - redXs.first + 1) / pxPerMm;
    expect(widthMm, closeTo(kIdCardWidthMm, 1.0));

    // The back lies below in landscape (rotated) and is blue.
    final row2 = ((35 + 54 + 15 + 27) * pxPerMm).round();
    final blueXs = [
      for (var x = 0; x < page.width; x++)
        if (page.getPixel(x, row2).b > 150 && page.getPixel(x, row2).r < 100) x,
    ];
    expect((blueXs.last - blueXs.first + 1) / pxPerMm, closeTo(kIdCardWidthMm, 1.0));
    // The margin stays white.
    expect(page.getPixel(20, 20).r, greaterThan(240));
  });

  test('password-protected PDF is AES-256 encrypted and contains no plaintext', () async {
    final tmp = await Directory.systemTemp.createTemp('openscanner_enc');
    addTearDown(() => tmp.delete(recursive: true));
    final jpg = p.join(tmp.path, 'page.jpg');
    final jpegBytes = img.encodeJpg(_fakeScan(w: 120, h: 160));
    File(jpg).writeAsBytesSync(jpegBytes);
    final pages = [
      PdfPageInput(jpg, const [
        OcrLine(text: 'Account number', left: 0.1, top: 0.1, width: 0.5, height: 0.05),
      ]),
    ];

    final plain = p.join(tmp.path, 'plain.pdf');
    final locked = p.join(tmp.path, 'locked.pdf');
    await ExportService.writePdf(pages, plain, 'Confidential report');
    await ExportService.writePdf(pages, locked, 'Confidential report', password: 'secret123');

    bool hasBytes(List<int> hay, List<int> needle) {
      outer:
      for (var i = 0; i <= hay.length - needle.length; i++) {
        for (var j = 0; j < needle.length; j++) {
          if (hay[i + j] != needle[j]) continue outer;
        }
        return true;
      }
      return false;
    }

    final plainBytes = File(plain).readAsBytesSync();
    final lockedBytes = File(locked).readAsBytesSync();
    final jpegHead = jpegBytes.sublist(0, 32);
    expect(hasBytes(plainBytes, jpegHead), isTrue);
    expect(hasBytes(lockedBytes, jpegHead), isFalse, reason: 'image must be encrypted');
    final text = latin1.decode(lockedBytes, allowInvalid: true);
    expect(text, contains('/Encrypt'));
    expect(text, contains('/AESV3'));
    expect(text, contains('/R 6'));
    expect(text, isNot(contains('Confidential report')), reason: 'metadata encrypted');
  });

  test('algorithm 2.B is deterministic and password dependent', () {
    final salt = Uint8List.fromList(List.generate(8, (i) => i));
    final a = PdfAes256Encryption.hash2B(Uint8List.fromList('abc'.codeUnits), salt, null);
    final b = PdfAes256Encryption.hash2B(Uint8List.fromList('abc'.codeUnits), salt, null);
    final c = PdfAes256Encryption.hash2B(Uint8List.fromList('abd'.codeUnits), salt, null);
    expect(a, hasLength(32));
    expect(a, b);
    expect(a, isNot(c));
  });

  group('AI text recognition', () {
    late Directory tmp;
    late File image;
    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('openscanner_ai');
      image = File(p.join(tmp.path, 'p.jpg'))
        ..writeAsBytesSync(img.encodeJpg(_fakeScan(w: 40, h: 60)));
    });
    tearDown(() => tmp.delete(recursive: true));

    test('sends image, model and key and reads the response', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'role': 'assistant', 'content': '  Agree\n• In my view …  '},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final text = await AiOcrService.transcribe(
        image,
        settings: AiSettings(baseUrl: 'https://example.test/v1/', model: 'test-model'),
        key: 'sk-secret',
        client: client,
      );
      expect(text, 'Agree\n• In my view …');
      expect(sent.url.toString(), 'https://example.test/v1/chat/completions');
      expect(sent.headers['Authorization'], 'Bearer sk-secret');
      final body = jsonDecode(sent.body) as Map<String, dynamic>;
      expect(body['model'], 'test-model');
      final content = (body['messages'] as List).first['content'] as List;
      final url = content[1]['image_url']['url'] as String;
      expect(url, startsWith('data:image/jpeg;base64,'));
      expect(base64Decode(url.split(',').last), image.readAsBytesSync());
    });

    test('no Authorization header without a key (local server)', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'b'},
              {'id': 'a'},
            ],
          }),
          200,
        );
      });
      final models = await AiOcrService.listModels(
        baseUrl: 'http://localhost:11434/v1',
        key: null,
        client: client,
      );
      expect(models, ['a', 'b']);
      expect(sent.headers.containsKey('Authorization'), isFalse);
    });

    test('error kinds and server details', () async {
      Future<AiOcrException> errorFor(int code, String body) async {
        try {
          await AiOcrService.transcribe(
            image,
            settings: AiSettings(),
            key: 'x',
            client: MockClient((_) async => http.Response(body, code)),
          );
        } on AiOcrException catch (e) {
          return e;
        }
        fail('no exception');
      }

      expect(
        await errorFor(
          401,
          jsonEncode({
            'error': {'message': 'Incorrect API key'},
          }),
        ),
        isA<AiOcrException>()
            .having((e) => e.kind, 'kind', AiOcrError.unauthorized)
            .having((e) => e.detail, 'detail', 'Incorrect API key'),
      );
      expect((await errorFor(429, '{}')).kind, AiOcrError.rateLimited);
      final server = await errorFor(500, 'broken');
      expect(server.kind, AiOcrError.server);
      expect(server.statusCode, 500);

      final en = lookupAppLocalizations(const Locale('en'));
      final de = lookupAppLocalizations(const Locale('de'));
      final unauthorized = await errorFor(
        401,
        jsonEncode({
          'error': {'message': 'Incorrect API key'},
        }),
      );
      expect(describeError(en, unauthorized), 'API key invalid or missing.\nIncorrect API key');
      expect(describeError(de, unauthorized), startsWith('API-Schlüssel ungültig'));
      expect(describeError(de, server), contains('500'));
    });

    test('response formats', () {
      expect(
        AiOcrService.parseCompletion(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': [
                    {'type': 'text', 'text': 'A'},
                    {'type': 'text', 'text': 'B'},
                  ],
                },
              },
            ],
          }),
        ),
        'AB',
      );
      expect(
        () => AiOcrService.parseCompletion(
          jsonEncode({
            'choices': [
              {
                'message': {'content': null, 'refusal': 'No.'},
              },
            ],
          }),
        ),
        throwsA(
          isA<AiOcrException>()
              .having((e) => e.kind, 'kind', AiOcrError.noText)
              .having((e) => e.detail, 'detail', 'No.'),
        ),
      );
    });

    test('AI text is kept in the index', () {
      final page = ScanPage(id: 'x', originalFile: 'o.jpg', renderedFile: 'r.jpg', aiText: 'Hello');
      final back = ScanPage.fromJson(jsonDecode(jsonEncode(page.toJson())) as Map<String, dynamic>);
      expect(back.aiText, 'Hello');
    });
  });

  group('live scanner', () {
    // Dark background with a bright sheet distorted by perspective, carrying
    // different "text lines" (dark bars) depending on [seed].
    GrayImage scene(List<double> quad, int seed, {int w = 240, int h = 320}) {
      final r = math.Random(seed);
      const pw = 300;
      const ph = 420;
      final page = Uint8List(pw * ph)..fillRange(0, pw * ph, 235);
      for (var y = 30; y < ph - 30; y += 14) {
        var x = 25;
        while (x < pw - 40) {
          final len = 15 + r.nextInt(45);
          for (var yy = y; yy < y + 6; yy++) {
            for (var xx = x; xx < math.min(pw - 25, x + len); xx++) {
              page[yy * pw + xx] = 40;
            }
          }
          x += len + 8 + r.nextInt(10);
        }
      }
      final pts = [for (var i = 0; i < 4; i++) (quad[i * 2] * (w - 1), quad[i * 2 + 1] * (h - 1))];
      final hm = homography(pts, [
        (0.0, 0.0),
        (pw - 1.0, 0.0),
        (pw - 1.0, ph - 1.0),
        (0.0, ph - 1.0),
      ]);
      final out = Uint8List(w * h);
      final noise = math.Random(seed + 1000);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final d = hm[6] * x + hm[7] * y + 1;
          final u = ((hm[0] * x + hm[1] * y + hm[2]) / d).round();
          final v = ((hm[3] * x + hm[4] * y + hm[5]) / d).round();
          final inside = u >= 0 && v >= 0 && u < pw && v < ph;
          final base = inside ? page[v * pw + u] : 70 + (x * 7 + y * 3) % 25;
          out[y * w + x] = (base + noise.nextInt(9) - 4).clamp(0, 255);
        }
      }
      return GrayImage(out, w, h);
    }

    const quadA = [0.15, 0.12, 0.85, 0.15, 0.88, 0.88, 0.12, 0.85];
    const quadB = [0.22, 0.18, 0.80, 0.10, 0.90, 0.82, 0.18, 0.92];

    test('detects the corners of a slanted sheet', () {
      for (final q in [quadA, quadB]) {
        final found = detectPage(scene(q, 1));
        expect(found, isNotNull);
        for (var i = 0; i < 8; i++) {
          expect((found![i] - q[i]).abs(), lessThan(0.02), reason: 'coordinate $i');
        }
      }
    });

    // Dark surface with a card of the given color (with a few light bars as
    // printing), RGB, distorted by perspective.
    img.Image cardScene(List<double> quad, (int, int, int) color, {int w = 240, int h = 320}) {
      const cw = 428; // 85.6 × 54 mm
      const ch = 270;
      final pts = [for (var i = 0; i < 4; i++) (quad[i * 2] * (w - 1), quad[i * 2 + 1] * (h - 1))];
      final hm = homography(pts, [
        (0.0, 0.0),
        (cw - 1.0, 0.0),
        (cw - 1.0, ch - 1.0),
        (0.0, ch - 1.0),
      ]);
      final out = img.Image(width: w, height: h);
      final noise = math.Random(7);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final d = hm[6] * x + hm[7] * y + 1;
          final u = ((hm[0] * x + hm[1] * y + hm[2]) / d).round();
          final v = ((hm[3] * x + hm[4] * y + hm[5]) / d).round();
          final inside = u >= 0 && v >= 0 && u < cw && v < ch;
          final printing = inside && u > 40 && u < 300 && (v ~/ 30).isOdd && v > 100 && v < 240;
          final (r, g, b) = !inside
              ? (35, 35, 40)
              : printing
              ? (220, 235, 220)
              : color;
          int n(int c) => (c + noise.nextInt(9) - 4).clamp(0, 255);
          out.setPixelRgb(x, y, n(r), n(g), n(b));
        }
      }
      return out;
    }

    test('colored card: found via brightness when whiteness fails', () async {
      const quad = [0.18, 0.36, 0.82, 0.33, 0.85, 0.63, 0.15, 0.65];
      final scene = cardScene(quad, (25, 140, 60)); // saturated green
      final white = grayFromImage(scene, whiteness: true);
      expect(detectPage(white), isNull, reason: 'green is dark in the whiteness image');

      final found = detectPageAny([() => white, () => grayFromImage(scene)]);
      expect(found, isNotNull);
      for (var i = 0; i < 8; i++) {
        expect((found!.quad[i] - quad[i]).abs(), lessThan(0.02), reason: 'coordinate $i');
      }

      final tmp = await Directory.systemTemp.createTemp('openscanner_card');
      addTearDown(() => tmp.delete(recursive: true));
      final photo = File(p.join(tmp.path, 'card.jpg'))..writeAsBytesSync(img.encodeJpg(scene));
      final still = analyzeStill(photo.path);
      expect(still.quad, isNotNull);
      expect(still.signature, isNotNull);
    });

    test('cards of other colors are found as well', () {
      const quad = [0.18, 0.36, 0.82, 0.33, 0.85, 0.63, 0.15, 0.65];
      const colors = {
        'red': (180, 30, 40),
        'blue': (30, 60, 170),
        'light blue': (120, 170, 220),
        'yellow': (220, 190, 30),
        'dark green': (20, 90, 45),
        'white': (235, 235, 235),
      };
      for (final MapEntry(key: name, value: color) in colors.entries) {
        final scene = cardScene(quad, color);
        final found = detectPageAny([
          () => grayFromImage(scene, whiteness: true),
          () => grayFromImage(scene),
        ]);
        expect(found, isNotNull, reason: name);
        for (var i = 0; i < 8; i++) {
          expect((found!.quad[i] - quad[i]).abs(), lessThan(0.02), reason: '$name, coordinate $i');
        }
      }
    });

    group('steady tracker', () {
      const base = [0.2, 0.2, 0.8, 0.2, 0.8, 0.8, 0.2, 0.8];
      final t0 = DateTime(2026);
      DateTime at(int ms) => t0.add(Duration(milliseconds: ms));
      List<double> shifted(double dx, double dy) => [
        for (var i = 0; i < 8; i++) base[i] + (i.isEven ? dx : dy),
      ];

      test('shaky hands (±2.5 % jitter) still trigger after 0.4 s', () {
        final t = SteadyTracker();
        final r = math.Random(3);
        var progress = 0.0;
        for (var ms = 0; ms <= 400; ms += 100) {
          final jitter = shifted((r.nextDouble() - 0.5) * 0.05, (r.nextDouble() - 0.5) * 0.05);
          progress = t.update(jitter, at(ms));
        }
        expect(progress, 1);
      });

      test('a real movement starts over', () {
        final t = SteadyTracker();
        t.update(base, at(0));
        t.update(base, at(300));
        expect(t.update(shifted(0.08, 0), at(350)), 0);
        expect(t.isSteady(at(700)), isFalse);
        expect(t.isSteady(at(750)), isTrue);
      });

      test('up to two missed frames are ignored, a third resets', () {
        final t = SteadyTracker();
        t.update(base, at(0));
        t.update(null, at(100));
        t.update(null, at(200));
        expect(t.update(base, at(400)), 1);
        t.reset();
        t.update(base, at(0));
        t.update(null, at(100));
        t.update(null, at(200));
        expect(t.update(null, at(300)), 0);
      });
    });

    test('no sheet → no detection', () {
      final g = scene(const [0, 0, 0.01, 0, 0.01, 0.01, 0, 0.01], 1);
      expect(detectPage(g), isNull);
      expect(
        detectPage(GrayImage(Uint8List(240 * 320)..fillRange(0, 240 * 320, 128), 240, 320)),
        isNull,
      );
    });

    test('same page similar, different page not', () {
      PageFingerprint fp(List<double> q, int seed) {
        final g = scene(q, seed);
        return PageFingerprint(pageSignature(g, detectPage(g)!));
      }

      final a1 = fp(quadA, 1);
      final a2 = fp(quadB, 1);
      final b = fp(quadA, 2);
      expect(signatureSimilarity(a1.signature, a2.signature), greaterThan(0.85));
      expect(signatureSimilarity(a1.signature, b.signature), lessThan(0.8));
      expect(isDuplicate(a1, a2), isTrue);
      expect(isDuplicate(a1, b), isFalse);
    });

    test('text decides when enough words were recognized', () {
      final sig = Float32List(kSignatureSide * kSignatureSide)..[0] = 1;
      final other = Float32List(kSignatureSide * kSignatureSide)..[1] = 1;
      final textA = wordSet(List.generate(20, (i) => 'word$i').join(' '));
      final textB = wordSet(List.generate(20, (i) => 'other$i').join(' '));
      // Different image, same text → duplicate
      expect(isDuplicate(PageFingerprint(sig, textA), PageFingerprint(other, textA)), isTrue);
      // Same image (e.g. same form), different text → not a duplicate
      expect(
        isDuplicate(
          PageFingerprint(sig, textA),
          PageFingerprint(Float32List.fromList(sig.map((v) => v * 0.99).toList()), textB),
        ),
        isTrue,
        reason: 'practically identical image (≥ 0.97) stays a duplicate',
      );
      final similar = Float32List(kSignatureSide * kSignatureSide)
        ..[0] = 0.9
        ..[1] = math.sqrt(1 - 0.81);
      expect(isDuplicate(PageFingerprint(sig, textA), PageFingerprint(similar, textB)), isFalse);
      expect(isDuplicate(PageFingerprint(sig), PageFingerprint(similar)), isTrue);
    });

    test('YUV: paper stays bright, skin turns dark', () {
      // 2 × 1 pixels: white on the left (Y 220, neutral), skin-colored on the right
      // (≈ RGB 220/160/120 → Y 172, U 101, V 162).
      final y = Uint8List.fromList([220, 172]);
      final u = Uint8List.fromList([128, 101]);
      final v = Uint8List.fromList([128, 162]);
      // Own UV value per pixel (stride 1, no subsampling in the test; via
      // uvPixelStride on the half-pixel index): x>>1 → both 0, hence
      // checked separately.
      GrayImage px(int i) => sampleLuma(
        Uint8List.fromList([y[i]]),
        width: 1,
        height: 1,
        rowStride: 1,
        u: Uint8List.fromList([u[i]]),
        v: Uint8List.fromList([v[i]]),
        uvRowStride: 1,
      );
      expect(px(0).data.first, closeTo(220, 2));
      expect(px(1).data.first, lessThan(135));
    });

    test('camera frame is downscaled and rotated', () {
      // 4 × 2 image, row stride 5 (padding), values = index
      final bytes = Uint8List.fromList([0, 1, 2, 3, 99, 4, 5, 6, 7, 99]);
      final g = sampleLuma(
        bytes,
        width: 4,
        height: 2,
        rowStride: 5,
        targetLong: 4,
        quarterTurns: 1,
      );
      expect((g.width, g.height), (2, 4));
      // Rotated 90° clockwise: first row = left column from bottom to top
      expect(g.data, [4, 0, 5, 1, 6, 2, 7, 3]);
    });
  });
}
