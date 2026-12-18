import 'dart:math' as math;

import '../models/ocr.dart';

/// Suggests document names from the recognized text of the first page,
/// e.g. "Rechnung Stadtwerke Weimar 2026-11-30".
///
/// Purely heuristic and offline: it looks for a document type keyword
/// ("Rechnung", "Invoice", …), the sender (a line near the top with a legal
/// form such as "GmbH" or an institution word such as "Sparkasse"), a
/// prominent heading and the document date. Returns up to three distinct
/// suggestions, best first; empty if nothing useful was found.
List<String> suggestDocumentNames(PageOcr ocr, {required DateTime fallbackDate}) {
  final lines = _linesOf(ocr);
  if (lines.isEmpty) return const [];

  final type = _findType(lines);
  final sender = _findSender(lines);
  final heading = _findHeading(lines, exclude: [?type, ?sender]);
  final date = _formatDate(_findDate(lines) ?? fallbackDate);

  final candidates = <List<String?>>[
    if (type != null) [type, sender, date],
    if (type != null && sender != null) [type, date],
    if (type == null && sender != null && heading != null) [heading, sender, date],
    if (type == null && sender != null) [sender, date],
    if (heading != null) [heading, date],
  ];
  final result = <String>[];
  for (final parts in candidates) {
    final name = _clean(parts.whereType<String>().join(' '));
    if (name.isNotEmpty && !result.any((r) => r.toLowerCase() == name.toLowerCase())) {
      result.add(name);
    }
    if (result.length == 3) break;
  }
  return result;
}

typedef _Line = ({String text, double top, double height});

List<_Line> _linesOf(PageOcr ocr) {
  if (ocr.lines.isNotEmpty) {
    final lines = [
      for (final l in ocr.lines)
        if (l.text.trim().isNotEmpty) (text: l.text.trim(), top: l.top, height: l.height),
    ]..sort((a, b) => a.top.compareTo(b.top));
    return lines;
  }
  // Text without positions (e.g. from the AI recognition): line order only.
  final texts = ocr.text.split('\n').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
  return [
    for (var i = 0; i < texts.length; i++)
      (text: texts[i], top: i / math.max(texts.length, 1), height: 0.0),
  ];
}

// --- Document type -------------------------------------------------------

/// Keywords for common document types (lowercase) with their display form.
/// German compounds ("Stromrechnung", "Beitragsbescheid") are recognized via
/// their ending and keep the whole word.
const _types = <String, String>{
  // German
  'rechnung': 'Rechnung',
  'mahnung': 'Mahnung',
  'zahlungserinnerung': 'Zahlungserinnerung',
  'gutschrift': 'Gutschrift',
  'angebot': 'Angebot',
  'kostenvoranschlag': 'Kostenvoranschlag',
  'auftragsbestätigung': 'Auftragsbestätigung',
  'bestellung': 'Bestellung',
  'lieferschein': 'Lieferschein',
  'quittung': 'Quittung',
  'kassenbon': 'Kassenbon',
  'beleg': 'Beleg',
  'vertrag': 'Vertrag',
  'kündigung': 'Kündigung',
  'kündigungsbestätigung': 'Kündigungsbestätigung',
  'bescheid': 'Bescheid',
  'bescheinigung': 'Bescheinigung',
  'arbeitsunfähigkeitsbescheinigung': 'Arbeitsunfähigkeitsbescheinigung',
  'attest': 'Attest',
  'arztbrief': 'Arztbrief',
  'befund': 'Befund',
  'rezept': 'Rezept',
  'überweisung': 'Überweisung',
  'kontoauszug': 'Kontoauszug',
  'abrechnung': 'Abrechnung',
  'lohnabrechnung': 'Lohnabrechnung',
  'gehaltsabrechnung': 'Gehaltsabrechnung',
  'nebenkostenabrechnung': 'Nebenkostenabrechnung',
  'versicherungsschein': 'Versicherungsschein',
  'police': 'Police',
  'zeugnis': 'Zeugnis',
  'urkunde': 'Urkunde',
  'vollmacht': 'Vollmacht',
  'antrag': 'Antrag',
  'einladung': 'Einladung',
  'protokoll': 'Protokoll',
  'garantie': 'Garantie',
  // English
  'invoice': 'Invoice',
  'receipt': 'Receipt',
  'reminder': 'Reminder',
  'credit note': 'Credit note',
  'quote': 'Quote',
  'quotation': 'Quotation',
  'estimate': 'Estimate',
  'purchase order': 'Purchase order',
  'order confirmation': 'Order confirmation',
  'delivery note': 'Delivery note',
  'contract': 'Contract',
  'agreement': 'Agreement',
  'statement': 'Statement',
  'bank statement': 'Bank statement',
  'payslip': 'Payslip',
  'pay slip': 'Payslip',
  'certificate': 'Certificate',
  'prescription': 'Prescription',
  'policy': 'Policy',
  'application': 'Application',
  'invitation': 'Invitation',
  'minutes': 'Minutes',
  'warranty': 'Warranty',
};

/// Short keywords that would match too many unrelated words as a compound
/// ending (e.g. "Ab*beleg*"), so they only count as whole words.
const _wholeWordOnly = {'beleg', 'police', 'antrag', 'quote', 'minutes', 'policy', 'statement'};

final _word = RegExp(r"[\p{L}][\p{L}\-]*", unicode: true);

String? _findType(List<_Line> lines) {
  final candidates = <({String name, double score})>[];
  for (final line in lines) {
    // Types in the body text ("… in Rechnung gestellt") are less reliable
    // than in the upper part or in large letters.
    if (line.top > 0.6) continue;
    final lower = line.text.toLowerCase();
    final words = _word.allMatches(line.text).map((m) => m.group(0)!).toList();
    final shortLine = words.length <= 5;
    for (final entry in _types.entries) {
      final key = entry.key;
      String? found;
      if (key.contains(' ')) {
        if (RegExp('\\b${RegExp.escape(key)}\\b').hasMatch(lower)) found = entry.value;
      } else {
        for (final w in words) {
          final wl = w.toLowerCase();
          if (wl == key) {
            found = entry.value;
          } else if (!_wholeWordOnly.contains(key) &&
              wl.length > key.length + 2 &&
              wl.endsWith(key) &&
              !wl.contains('-')) {
            found = _capitalize(w); // compound, e.g. "Stromrechnung"
          }
          if (found != null) break;
        }
      }
      if (found != null) {
        // Prefer headings (short lines, large letters) and lines near the top.
        final score = (shortLine ? 2 : 0) + line.height * 20 + (1 - line.top);
        candidates.add((name: found, score: score));
      }
    }
  }
  if (candidates.isEmpty) return null;
  candidates.sort((a, b) => b.score.compareTo(a.score));
  return candidates.first.name;
}

// --- Sender --------------------------------------------------------------

final _legalForm = RegExp(
  r'\b(GmbH(\s*&\s*Co\.?\s*KG)?|gGmbH|mbH|AG|KG|OHG|GbR|UG(\s*\(haftungsbeschränkt\))?|e\.\s?V\.|eG|SE|KGaA|Ltd\.?|Limited|Inc\.?|LLC|Corp\.?|PLC|S\.A\.|B\.V\.|S\.r\.l\.)(?=$|[\s,.·|/])',
);

final _institution = RegExp(
  r'\b(Stadtwerke|Sparkasse|Volksbank|Raiffeisenbank|[\p{L}]*[Bb]ank|[\p{L}]*[Vv]ersicherung|Krankenkasse|AOK|Techniker Krankenkasse|Barmer|DAK|IKK|BKK|Finanzamt|Rentenversicherung|Agentur für Arbeit|Jobcenter|Landratsamt|Stadtverwaltung|Bürgeramt|Rathaus|Gemeinde|Stadt|Klinikum|Krankenhaus|Universität|Hochschule|Praxis|Kanzlei|Verwaltung|Amtsgericht|Telekom|Vodafone)\b',
  unicode: true,
);

String? _findSender(List<_Line> lines) {
  for (final line in lines) {
    if (line.top > 0.4) break;
    final legal = _legalForm.firstMatch(line.text);
    final inst = _institution.firstMatch(line.text);
    if (legal == null && inst == null) continue;
    // Return-address lines: "Stadtwerke Weimar GmbH · Industriestr. 2 · 99427 Weimar"
    final parts = line.text.split(RegExp(r'\s*[,·•|]\s*|\s+[-–]\s+'));
    final part = parts.firstWhere(
      (p) => _legalForm.hasMatch(p) || _institution.hasMatch(p),
      orElse: () => parts.first,
    );
    var name = part.replaceAll(_legalForm, '').replaceAll(RegExp(r'\s+'), ' ').trim();
    name = name.replaceAll(RegExp(r'[\s,.&-]+$'), '');
    if (_letters(name) < 3 || _looksLikeAddress(name)) continue;
    final words = name.split(' ');
    if (words.length > 5) name = words.take(5).join(' ');
    return name;
  }
  return null;
}

bool _looksLikeAddress(String s) =>
    RegExp(r'\d{5}').hasMatch(s) ||
    RegExp(
      r'(str\.|straße|strasse|weg|platz|allee|postfach)\s*\d',
      caseSensitive: false,
    ).hasMatch(s);

// --- Heading -------------------------------------------------------------

String? _findHeading(List<_Line> lines, {required List<String> exclude}) {
  final heights = lines.map((l) => l.height).where((h) => h > 0).toList()..sort();
  if (heights.isEmpty) return null; // no positions: no reliable heading
  final median = heights[heights.length ~/ 2];
  _Line? best;
  for (final line in lines) {
    if (line.top > 0.5) break;
    if (line.height < median * 1.3) continue;
    final text = line.text;
    final words = text.split(RegExp(r'\s+'));
    if (_letters(text) < 4 || words.length > 8 || text.length > 50) continue;
    if (_findDate([line]) != null || _looksLikeAddress(text)) continue;
    if (exclude.any((e) => text.toLowerCase() == e.toLowerCase())) continue;
    if (best == null || line.height > best.height) best = line;
  }
  return best == null ? null : _titleCaseIfShouting(best.text);
}

/// "STROMRECHNUNG 2026" → "Stromrechnung 2026"; mixed case stays as is.
String _titleCaseIfShouting(String s) {
  final letters = s.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');
  if (letters.length < 4 || letters != letters.toUpperCase()) return s;
  return s.toLowerCase().split(' ').map(_capitalize).join(' ');
}

// --- Date ----------------------------------------------------------------

const _months = <String, int>{
  'januar': 1,
  'jänner': 1,
  'jan': 1,
  'january': 1,
  'februar': 2,
  'feb': 2,
  'february': 2,
  'märz': 3,
  'maerz': 3,
  'mär': 3,
  'mar': 3,
  'march': 3,
  'april': 4,
  'apr': 4,
  'mai': 5,
  'may': 5,
  'juni': 6,
  'jun': 6,
  'june': 6,
  'juli': 7,
  'jul': 7,
  'july': 7,
  'august': 8,
  'aug': 8,
  'september': 9,
  'sep': 9,
  'sept': 9,
  'oktober': 10,
  'okt': 10,
  'oct': 10,
  'october': 10,
  'november': 11,
  'nov': 11,
  'dezember': 12,
  'dez': 12,
  'dec': 12,
  'december': 12,
};

final _monthNames = _months.keys.join('|');
final _numericDe = RegExp(r'(?<!\d)(\d{1,2})\.\s?(\d{1,2})\.\s?(\d{4}|\d{2})(?!\d)');
final _iso = RegExp(r'(?<!\d)(\d{4})-(\d{2})-(\d{2})(?!\d)');
final _dayMonthName = RegExp(
  '(?<!\\d)(\\d{1,2})\\.?\\s+($_monthNames)\\.?\\s+(\\d{4})(?!\\d)',
  caseSensitive: false,
);
final _monthNameDay = RegExp(
  '\\b($_monthNames)\\.?\\s+(\\d{1,2}),?\\s+(\\d{4})(?!\\d)',
  caseSensitive: false,
);

/// Words near the actual document date ("Datum", "Rechnungsdatum", "Date").
final _dateHint = RegExp(r'datum|date|\bvom\b|\bdated\b', caseSensitive: false);

/// Dates that are clearly not the document date.
final _notDocDate = RegExp(
  r'geb\.|geboren|birth|fällig|\bdue\b|gültig|\bvalid|zeitraum|period|\bbis\b|\buntil\b',
  caseSensitive: false,
);

DateTime? _findDate(List<_Line> lines) {
  DateTime? first;
  for (final line in lines) {
    if (_notDocDate.hasMatch(line.text)) continue;
    final date = _parseDate(line.text);
    if (date == null) continue;
    if (_dateHint.hasMatch(line.text)) return date;
    first ??= date;
  }
  return first;
}

DateTime? _parseDate(String s) {
  DateTime? make(int y, int m, int d) {
    if (y < 100) y += 2000;
    final now = DateTime.now();
    if (y < 1950 || y > now.year + 1 || m < 1 || m > 12 || d < 1) return null;
    final date = DateTime(y, m, d);
    return date.month == m ? date : null; // rejects 31.02.
  }

  for (final m in _numericDe.allMatches(s)) {
    final d = make(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
    if (d != null) return d;
  }
  for (final m in _iso.allMatches(s)) {
    final d = make(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    if (d != null) return d;
  }
  for (final m in _dayMonthName.allMatches(s)) {
    final d = make(int.parse(m[3]!), _months[m[2]!.toLowerCase()]!, int.parse(m[1]!));
    if (d != null) return d;
  }
  for (final m in _monthNameDay.allMatches(s)) {
    final d = make(int.parse(m[3]!), _months[m[1]!.toLowerCase()]!, int.parse(m[2]!));
    if (d != null) return d;
  }
  return null;
}

String _formatDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// --- Helpers -------------------------------------------------------------

int _letters(String s) => RegExp(r'\p{L}', unicode: true).allMatches(s).length;

String _capitalize(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase();

/// Removes characters that are invalid in file names (the name is used for
/// exported files) and limits the length.
String _clean(String s) {
  var r = s.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (r.length > 60) r = r.substring(0, 60).trim();
  return r;
}
