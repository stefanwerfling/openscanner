import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:intl/intl.dart';

import 'fact_service.dart';

/// Reads QR codes and barcodes on document pages (on the device, with the
/// bundled ML Kit model) and turns them into [DocumentFact]s.
class CodeService {
  CodeService._();

  static bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Scans the images at [paths] (the unedited page photos) and returns the
  /// codes found, without duplicates. Errors on single pages are skipped.
  static Future<List<DocumentFact>> scan(List<String> paths, {String? locale}) async {
    if (!isSupported || paths.isEmpty) return const [];
    final scanner = BarcodeScanner();
    final facts = <DocumentFact>{};
    try {
      for (final path in paths) {
        try {
          final codes = await scanner.processImage(InputImage.fromFilePath(path));
          for (final code in codes) {
            final fact = factFromBarcode(code, locale: locale);
            if (fact != null) facts.add(fact);
          }
        } catch (e) {
          debugPrint('Code scan failed for $path: $e');
        }
      }
    } finally {
      await scanner.close();
    }
    debugPrint('Codes found: ${facts.length}');
    // Payment codes first, the most useful detail on an invoice.
    return facts.toList()..sort((a, b) => a.kind.index.compareTo(b.kind.index));
  }

  /// Converts a scanned code; `null` if it holds nothing useful.
  @visibleForTesting
  static DocumentFact? factFromBarcode(Barcode code, {String? locale}) {
    final raw = (code.rawValue ?? code.displayValue ?? '').trim();
    if (raw.isEmpty) return null;
    final payment = parseEpc(raw, locale: locale);
    if (payment != null) return payment;

    String clean(String? s) => (s ?? '').trim();
    final value = code.value;
    switch (value) {
      case BarcodeWifi(:final ssid, :final password):
        final name = clean(ssid);
        return DocumentFact(
          FactKind.wifi,
          name.isEmpty ? raw : name,
          fromCode: true,
          fields: [
            if (name.isNotEmpty) (FactField.network, name),
            if (clean(password).isNotEmpty) (FactField.password, clean(password)),
          ],
        );
      case BarcodeUrl(:final url) when clean(url).isNotEmpty:
        return DocumentFact(FactKind.url, clean(url), fromCode: true);
      case BarcodeEmail(:final address) when clean(address).isNotEmpty:
        return DocumentFact(FactKind.email, clean(address), fromCode: true);
      case BarcodePhone(:final number) when clean(number).isNotEmpty:
        return DocumentFact(FactKind.phone, clean(number), fromCode: true);
      case BarcodeSMS(:final phoneNumber) when clean(phoneNumber).isNotEmpty:
        return DocumentFact(FactKind.phone, clean(phoneNumber), fromCode: true);
      case BarcodeGeoPoint(:final latitude?, :final longitude?):
        return DocumentFact(FactKind.address, '$latitude, $longitude', fromCode: true);
      case BarcodeContactInfo():
        final fields = <(FactField, String)>[
          if (clean(value.formattedName).isNotEmpty) (FactField.name, clean(value.formattedName)),
          if (clean(value.organizationName).isNotEmpty)
            (FactField.organization, clean(value.organizationName)),
          for (final p in value.phoneNumbers)
            if (clean(p.number).isNotEmpty) (FactField.phone, clean(p.number)),
          for (final e in value.emails)
            if (clean(e.address).isNotEmpty) (FactField.email, clean(e.address)),
          for (final a in value.addresses)
            if (a.addressLines.isNotEmpty) (FactField.address, a.addressLines.join(', ')),
          for (final u in value.urls)
            if (u.trim().isNotEmpty) (FactField.url, u.trim()),
        ];
        final title = fields.isEmpty ? raw : fields.first.$2;
        return DocumentFact(FactKind.contact, title, fields: fields, fromCode: true);
      default:
        final text = raw.replaceAll(RegExp(r'\s+'), ' ');
        if (RegExp(r'^https?://', caseSensitive: false).hasMatch(text)) {
          return DocumentFact(FactKind.url, text, fromCode: true);
        }
        return DocumentFact(FactKind.code, text, fromCode: true);
    }
  }

  /// Parses an EPC069-12 payment code ("GiroCode", "BCD" header), as printed
  /// on German and other SEPA invoices. Returns `null` for other content.
  static DocumentFact? parseEpc(String raw, {String? locale}) {
    final lines = raw.split(RegExp(r'\r?\n'));
    if (lines.length < 7 || lines[0].trim() != 'BCD' || lines[3].trim() != 'SCT') return null;
    String line(int i) => i < lines.length ? lines[i].trim() : '';
    final bic = line(4);
    final name = line(5);
    final iban = line(6).replaceAll(' ', '');
    if (iban.isEmpty) return null;
    final amountMatch = RegExp(r'^EUR(\d+(?:\.\d{1,2})?)$').firstMatch(line(7));
    final amount = amountMatch == null
        ? null
        : NumberFormat.currency(locale: locale, name: 'EUR', symbol: '€')
            .format(double.parse(amountMatch.group(1)!));
    // Structured creditor reference (line 10) or free remittance text (11).
    final reference = line(9).isNotEmpty ? line(9) : line(10);
    return DocumentFact(
      FactKind.payment,
      [if (name.isNotEmpty) name, ?amount].join(' · ').ifEmpty(iban),
      fromCode: true,
      fields: [
        if (name.isNotEmpty) (FactField.recipient, name),
        (FactField.iban, iban),
        if (bic.isNotEmpty) (FactField.bic, bic),
        if (amount != null) (FactField.amount, amount),
        if (reference.isNotEmpty) (FactField.reference, reference),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
