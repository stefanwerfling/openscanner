import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_entity_extraction/google_mlkit_entity_extraction.dart';

/// Kind of a useful detail found in a document's text or in a QR code or
/// barcode on its pages.
enum FactKind {
  /// Transfer data from a payment QR code (GiroCode / EPC).
  payment,
  amount,
  date,
  iban,
  tracking,
  phone,
  email,
  url,
  address,
  wifi,
  contact,

  /// Any other code content (plain text, product number …).
  code,
}

/// A labeled part of a detail, e.g. the IBAN of a payment code.
enum FactField { recipient, iban, bic, amount, reference, network, password, name, organization, phone, email, address, url }

/// A detail found in a document, e.g. an amount, an IBAN or a QR code.
@immutable
class DocumentFact {
  const DocumentFact(this.kind, this.text, {this.fields = const [], this.fromCode = false});

  final FactKind kind;

  /// The text as it appears in the document (whitespace normalized), or a
  /// short summary for codes.
  final String text;

  /// Parts that can be copied one by one (payment, Wi-Fi, contact codes).
  final List<(FactField, String)> fields;

  /// Whether this was read from a QR code or barcode.
  final bool fromCode;

  @override
  bool operator ==(Object other) => other is DocumentFact && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => '${kind.name}: $text';
}

/// Finds amounts, dates, IBANs, phone numbers and similar details in
/// recognized text with ML Kit entity extraction. Runs on the device; the
/// language model (a few MB) is downloaded once on first use.
class FactService {
  FactService._();

  static bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Returns the details found in [text], or an empty list if extraction is
  /// unavailable (e.g. offline before the model was downloaded).
  static Future<List<DocumentFact>> extract(String text) async {
    if (!isSupported || text.trim().isEmpty) return const [];
    final extractor = EntityExtractor(language: guessLanguage(text));
    try {
      final annotations = await extractor.annotateText(
        text,
        entityTypesFilter: _kinds.keys.toList(),
      );
      return collectFacts([
        for (final a in annotations)
          for (final e in a.entities) (e.type, a.text),
      ]);
    } catch (e) {
      debugPrint('Fact extraction failed: $e');
      return const [];
    } finally {
      await extractor.close();
    }
  }

  static const _kinds = {
    EntityType.money: FactKind.amount,
    EntityType.dateTime: FactKind.date,
    EntityType.iban: FactKind.iban,
    EntityType.trackingNumber: FactKind.tracking,
    EntityType.phone: FactKind.phone,
    EntityType.email: FactKind.email,
    EntityType.url: FactKind.url,
    EntityType.address: FactKind.address,
  };

  /// Maximum number of facts shown per kind.
  static const maxPerKind = 4;

  /// Turns raw (type, text) hits into a deduplicated list ordered by
  /// [FactKind], at most [maxPerKind] per kind.
  @visibleForTesting
  static List<DocumentFact> collectFacts(List<(EntityType, String)> hits) {
    final byKind = <FactKind, List<DocumentFact>>{};
    for (final (type, raw) in hits) {
      final kind = _kinds[type];
      if (kind == null) continue;
      final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isEmpty) continue;
      // Bare years and times of day are rarely what the user is after.
      if (kind == FactKind.date && !_isUsefulDate(text)) continue;
      final list = byKind.putIfAbsent(kind, () => []);
      final fact = DocumentFact(kind, text);
      if (list.length < maxPerKind && !list.contains(fact)) list.add(fact);
    }
    final all = [
      for (final kind in FactKind.values) ...?byKind[kind],
    ];
    // ML Kit also reports pieces of longer details, e.g. digits of an IBAN
    // as a phone number or the domain of an email address as a link.
    String compact(String s) => s.replaceAll(RegExp(r'[\s\-()/.]'), '').toLowerCase();
    return [
      for (final fact in all)
        if (!all.any(
          (other) =>
              other.kind != fact.kind &&
              other.text.length > fact.text.length &&
              compact(other.text).contains(compact(fact.text)),
        ))
          fact,
    ];
  }

  static bool _isUsefulDate(String text) {
    if (!RegExp(r'\d').hasMatch(text)) return false; // "Montag", "morgen"
    if (RegExp(r'^\d{4}$').hasMatch(text)) return false; // a bare year
    // A time of day ("14:30", "9.15 Uhr"); "18.12" alone is a date.
    final time = RegExp(r'^\d{1,2}(:\d{2}( ?(uhr|h|am|pm))?|\.\d{2} ?(uhr|h))$', caseSensitive: false);
    return !time.hasMatch(text);
  }

  /// Picks German or English by counting common function words.
  @visibleForTesting
  static EntityExtractorLanguage guessLanguage(String text) {
    final words = RegExp(r'[a-zäöüß]+').allMatches(text.toLowerCase()).map((m) => m.group(0)!);
    var de = 0;
    var en = 0;
    for (final w in words) {
      if (_german.contains(w)) de++;
      if (_english.contains(w)) en++;
    }
    return de >= en ? EntityExtractorLanguage.german : EntityExtractorLanguage.english;
  }

  static const _german = {
    'der', 'die', 'das', 'und', 'ist', 'nicht', 'mit', 'für', 'von', 'sie', 'wir', 'ihr',
    'ihre', 'bitte', 'den', 'dem', 'des', 'ein', 'eine', 'auf', 'zu', 'im', 'bei', 'oder',
  };
  static const _english = {
    'the', 'and', 'is', 'not', 'with', 'for', 'of', 'you', 'we', 'your', 'please', 'to',
    'a', 'an', 'on', 'in', 'at', 'or', 'was', 'were', 'this', 'that',
  };
}
