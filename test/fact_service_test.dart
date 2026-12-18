import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_entity_extraction/google_mlkit_entity_extraction.dart';
import 'package:openscanner/screens/fact_bar.dart';
import 'package:openscanner/services/fact_service.dart';

void main() {
  group('collectFacts', () {
    test('orders by kind, normalizes whitespace and removes duplicates', () {
      final facts = FactService.collectFacts([
        (EntityType.phone, '0711  123456'),
        (EntityType.money, '49,90 €'),
        (EntityType.iban, 'DE89 3704 0044\n0532 0130 00'),
        (EntityType.money, '49,90 €'),
        (EntityType.unknown, 'ignored'),
      ]);
      expect(facts, const [
        DocumentFact(FactKind.amount, '49,90 €'),
        DocumentFact(FactKind.iban, 'DE89 3704 0044 0532 0130 00'),
        DocumentFact(FactKind.phone, '0711 123456'),
      ]);
    });

    test('drops bare years, times and weekday words but keeps dates', () {
      final facts = FactService.collectFacts([
        (EntityType.dateTime, '2026'),
        (EntityType.dateTime, '14:30'),
        (EntityType.dateTime, '9.15 Uhr'),
        (EntityType.dateTime, 'Montag'),
        (EntityType.dateTime, '18.12.2026'),
        (EntityType.dateTime, '18.12'),
        (EntityType.dateTime, '1. Januar 2027'),
      ]);
      expect(facts.map((f) => f.text), ['18.12.2026', '18.12', '1. Januar 2027']);
    });

    test('drops pieces of longer details', () {
      final facts = FactService.collectFacts([
        (EntityType.iban, 'DE89 3704 0044 0532 0130 00'),
        (EntityType.phone, '0044 0532 0130'),
        (EntityType.phone, '0711 123456'),
        (EntityType.email, 'info@stadtwerke-muster.de'),
        (EntityType.url, '-muster.de'),
      ]);
      expect(facts.map((f) => f.text), [
        'DE89 3704 0044 0532 0130 00',
        '0711 123456',
        'info@stadtwerke-muster.de',
      ]);
    });

    test('keeps at most maxPerKind facts per kind', () {
      final facts = FactService.collectFacts([
        for (var i = 0; i < 10; i++) (EntityType.money, '$i,00 €'),
      ]);
      expect(facts, hasLength(FactService.maxPerKind));
    });
  });

  test('guessLanguage', () {
    expect(
      FactService.guessLanguage('Bitte überweisen Sie den Betrag auf das Konto der Firma.'),
      EntityExtractorLanguage.german,
    );
    expect(
      FactService.guessLanguage('Please transfer the amount to the account of the company.'),
      EntityExtractorLanguage.english,
    );
  });

  test('links and copy values', () {
    expect(
      factUri(const DocumentFact(FactKind.phone, '+49 (711) 12-34')).toString(),
      'tel:+497111234',
    );
    expect(
      factUri(const DocumentFact(FactKind.url, 'www.example.com/a')).toString(),
      'https://www.example.com/a',
    );
    expect(
      factUri(const DocumentFact(FactKind.email, 'info@example.com')).toString(),
      'mailto:info@example.com',
    );
    expect(
      factUri(const DocumentFact(FactKind.address, 'Hauptstr. 1, Berlin')).toString(),
      'geo:0,0?q=Hauptstr.%201%2C%20Berlin',
    );
    expect(factUri(const DocumentFact(FactKind.amount, '5 €')), isNull);
    expect(
      factCopyValue(const DocumentFact(FactKind.iban, 'DE89 3704 0044 0532 0130 00')),
      'DE89370400440532013000',
    );
  });
}
