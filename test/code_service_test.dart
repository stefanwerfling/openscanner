import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:openscanner/services/code_service.dart';
import 'package:openscanner/services/fact_service.dart';

Barcode _code(String raw, {BarcodeType type = BarcodeType.text, BarcodeValue? value}) => Barcode(
  type: type,
  format: BarcodeFormat.qrCode,
  displayValue: raw,
  rawValue: raw,
  rawBytes: null,
  boundingBox: Rect.zero,
  cornerPoints: const [],
  value: value,
);

void main() {
  group('parseEpc', () {
    test('reads a GiroCode with amount and reference', () {
      const raw = 'BCD\n002\n1\nSCT\nCOBADEFFXXX\nStadtwerke Musterstadt\n'
          'DE89 3704 0044 0532 0130 00\nEUR123.4\n\nRF18539007547034\n';
      final fact = CodeService.parseEpc(raw, locale: 'de')!;
      expect(fact.kind, FactKind.payment);
      expect(fact.fromCode, isTrue);
      expect(fact.text, 'Stadtwerke Musterstadt · 123,40\u00a0€');
      expect(fact.fields, [
        (FactField.recipient, 'Stadtwerke Musterstadt'),
        (FactField.iban, 'DE89370400440532013000'),
        (FactField.bic, 'COBADEFFXXX'),
        (FactField.amount, '123,40\u00a0€'),
        (FactField.reference, 'RF18539007547034'),
      ]);
    });

    test('uses the remittance text and works without BIC and amount', () {
      const raw = 'BCD\r\n002\r\n1\r\nSCT\r\n\r\nVerein e.V.\r\nDE02120300000000202051\r\n'
          '\r\n\r\n\r\nMitgliedsbeitrag 2027';
      final fact = CodeService.parseEpc(raw, locale: 'de')!;
      expect(fact.text, 'Verein e.V.');
      expect(fact.fields, [
        (FactField.recipient, 'Verein e.V.'),
        (FactField.iban, 'DE02120300000000202051'),
        (FactField.reference, 'Mitgliedsbeitrag 2027'),
      ]);
    });

    test('ignores other content', () {
      expect(CodeService.parseEpc('https://example.com'), isNull);
      expect(CodeService.parseEpc('BCD\n002\n1\nXYZ\n\nName\nDE02120300000000202051'), isNull);
    });
  });

  group('factFromBarcode', () {
    test('Wi-Fi code exposes network and password', () {
      final fact = CodeService.factFromBarcode(
        _code(
          'WIFI:S:Home;T:WPA;P:secret;;',
          type: BarcodeType.wifi,
          value: BarcodeWifi(ssid: 'Home', password: 'secret', encryptionType: 2),
        ),
      )!;
      expect(fact.kind, FactKind.wifi);
      expect(fact.text, 'Home');
      expect(fact.fields, [(FactField.network, 'Home'), (FactField.password, 'secret')]);
    });

    test('URL code becomes a link', () {
      final fact = CodeService.factFromBarcode(
        _code('https://example.com/x', type: BarcodeType.url, value: BarcodeUrl(url: 'https://example.com/x')),
      )!;
      expect(fact, const DocumentFact(FactKind.url, 'https://example.com/x'));
    });

    test('plain text and product numbers become codes; links in text are detected', () {
      expect(CodeService.factFromBarcode(_code('4006381333931'))!.kind, FactKind.code);
      expect(CodeService.factFromBarcode(_code('http://a.de'))!.kind, FactKind.url);
      expect(CodeService.factFromBarcode(_code('  ')), isNull);
    });
  });
}
