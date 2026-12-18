import 'package:flutter_test/flutter_test.dart';
import 'package:openscanner/models/ocr.dart';
import 'package:openscanner/services/name_suggester.dart';

/// Builds a page from (text, top, height) triples.
PageOcr page(List<(String, double, double)> lines) => PageOcr(
  text: lines.map((l) => l.$1).join('\n'),
  lines: [
    for (final (t, top, h) in lines) OcrLine(text: t, left: 0.1, top: top, width: 0.6, height: h),
  ],
);

void main() {
  final scanDate = DateTime(2026, 12, 18);

  test('German invoice: type, sender from the return address, invoice date', () {
    final ocr = page([
      ('Stadtwerke Weimar GmbH · Industriestraße 2 · 99427 Weimar', 0.08, 0.012),
      ('Max Mustermann', 0.14, 0.018),
      ('Goethestr. 5', 0.16, 0.018),
      ('99423 Weimar', 0.18, 0.018),
      ('Rechnungsdatum: 30.11.2026', 0.22, 0.018),
      ('Stromrechnung', 0.30, 0.035),
      ('Abrechnungszeitraum 01.11.2026 bis 30.11.2026', 0.36, 0.018),
      ('Bitte überweisen Sie den Betrag bis zum 15.12.2026.', 0.70, 0.018),
    ]);
    final names = suggestDocumentNames(ocr, fallbackDate: scanDate);
    expect(names.first, 'Stromrechnung Stadtwerke Weimar 2026-11-30');
    expect(names, contains('Stromrechnung 2026-11-30'));
  });

  test('a type word in the body text does not win over the heading', () {
    final ocr = page([
      ('Sparkasse Mittelthüringen', 0.05, 0.02),
      ('Weimar, 2. März 2026', 0.20, 0.018),
      ('Kontoauszug', 0.28, 0.03),
      ('Die Gebühr wird Ihnen in Rechnung gestellt.', 0.50, 0.018),
    ]);
    expect(
      suggestDocumentNames(ocr, fallbackDate: scanDate).first,
      'Kontoauszug Sparkasse Mittelthüringen 2026-03-02',
    );
  });

  test('English receipt with a month name date', () {
    final ocr = page([
      ('ACME Hardware Inc.', 0.05, 0.03),
      ('RECEIPT', 0.12, 0.03),
      ('Date: March 5, 2026', 0.18, 0.015),
      ('Hammer 12.99', 0.30, 0.015),
    ]);
    expect(
      suggestDocumentNames(ocr, fallbackDate: scanDate).first,
      'Receipt ACME Hardware 2026-03-05',
    );
  });

  test('compound contract name and the scan date when the page has no date', () {
    final ocr = page([
      ('Mietvertrag', 0.10, 0.04),
      ('zwischen Herrn Müller (Vermieter) und Frau Schmidt (Mieterin)', 0.2, 0.015),
      ('Geboren am 01.02.1980', 0.25, 0.015),
    ]);
    expect(suggestDocumentNames(ocr, fallbackDate: scanDate).first, 'Mietvertrag 2026-12-18');
  });

  test('without a known type, a large heading is used', () {
    final ocr = page([
      ('Elternbrief Klassenfahrt', 0.08, 0.04),
      ('Liebe Eltern,', 0.20, 0.015),
      ('die Klassenfahrt findet am 12.05.2026 statt.', 0.25, 0.015),
      ('Viele Grüße', 0.40, 0.015),
    ]);
    expect(
      suggestDocumentNames(ocr, fallbackDate: scanDate).first,
      'Elternbrief Klassenfahrt 2026-05-12',
    );
  });

  test('text without positions (AI recognition) still works', () {
    const ocr = PageOcr(
      text: 'Finanzamt Weimar\nBescheid für 2025 über Einkommensteuer\nDatum 14.08.2026',
      lines: [],
    );
    expect(
      suggestDocumentNames(ocr, fallbackDate: scanDate).first,
      'Bescheid Finanzamt Weimar 2026-08-14',
    );
  });

  test('nothing useful → no suggestion; invalid dates are ignored', () {
    expect(
      suggestDocumentNames(
        const PageOcr(text: '', lines: []),
        fallbackDate: scanDate,
      ),
      isEmpty,
    );
    expect(
      suggestDocumentNames(
        page([('hello world', 0.1, 0.015), ('some text 31.02.2026', 0.2, 0.015)]),
        fallbackDate: scanDate,
      ),
      isEmpty,
    );
  });

  test('invalid file name characters are removed', () {
    final ocr = page([('Angebot', 0.1, 0.04), ('Muster/Partner GmbH', 0.05, 0.02)]);
    final name = suggestDocumentNames(ocr, fallbackDate: scanDate).first;
    expect(name, isNot(contains('/')));
    expect(name, startsWith('Angebot'));
  });
}
