import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/document.dart';
import '../models/ocr.dart';
import 'document_store.dart';
import 'pdf_encryption.dart';

/// Export als PDF oder JPG und Teilen über das System-Menü.
class ExportService {
  static String safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), '_').trim();
    return cleaned.isEmpty ? 'Dokument' : cleaned;
  }

  static Future<Directory> _exportDir() async {
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'export'));
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    return dir;
  }

  /// Erstellt eine PDF-Datei aus den Seiten des Dokuments. Mit [searchable]
  /// wird der gespeicherte erkannte Text als unsichtbare Ebene eingebettet
  /// (die Texterkennung muss vorher gelaufen sein).
  static Future<File> buildPdf(
    ScanDocument doc, {
    List<ScanPage>? pages,
    bool searchable = false,
    String? password,
  }) async {
    final store = DocumentStore.instance;
    final inputs = <PdfPageInput>[];
    for (final pg in pages ?? doc.pages) {
      final ocr = searchable ? await store.loadOcr(doc, pg) : null;
      inputs.add(PdfPageInput(store.pageFile(doc, pg).path, ocr?.lines));
    }
    final out = p.join((await _exportDir()).path, '${safeFileName(doc.name)}.pdf');
    await _writePdfInIsolate(inputs, out, doc.name, password);
    return File(out);
  }

  /// Schreibt die Seiten als PDF nach [outPath]. Jede Seite hat A4-Breite
  /// (bzw. -Höhe im Querformat) und das Seitenverhältnis des Bildes.
  /// Mit [password] wird das PDF mit AES-256 verschlüsselt und lässt sich
  /// nur mit diesem Passwort öffnen.
  static Future<void> writePdf(
    List<PdfPageInput> pages,
    String outPath,
    String title, {
    String? password,
  }) async {
    final pdf = pw.Document(title: title, creator: 'OpenScanner');
    if (password != null && password.isNotEmpty) {
      pdf.document.encryption = PdfAes256Encryption(pdf.document, userPassword: password);
    }
    final font = pw.Font.helvetica();
    for (final page in pages) {
      final image = pw.MemoryImage(File(page.imagePath).readAsBytesSync());
      final w = (image.width ?? 1).toDouble();
      final h = (image.height ?? 1).toDouble();
      final format = w > h
          ? PdfPageFormat(PdfPageFormat.a4.height, PdfPageFormat.a4.height * h / w)
          : PdfPageFormat(PdfPageFormat.a4.width, PdfPageFormat.a4.width * h / w);
      final lines = page.lines ?? const <OcrLine>[];
      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Stack(
            children: [
              pw.Positioned.fill(child: pw.Image(image, fit: pw.BoxFit.fill)),
              for (final line in lines)
                if (line.width > 0 && line.height > 0 && _pdfText(line.text).isNotEmpty)
                  pw.Positioned(
                    left: line.left * format.width,
                    top: line.top * format.height,
                    child: pw.SizedBox(
                      width: line.width * format.width,
                      height: line.height * format.height,
                      child: pw.FittedBox(
                        fit: pw.BoxFit.fill,
                        child: pw.Text(
                          _pdfText(line.text),
                          style: pw.TextStyle(
                            font: font,
                            fontSize: 10,
                            renderingMode: PdfTextRenderingMode.invisible,
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    }
    await File(outPath).writeAsBytes(await pdf.save());
  }

  /// Die eingebaute PDF-Schrift kennt nur Latin-1; typografische Zeichen
  /// werden ersetzt, alles andere wird zu „?“.
  static String _pdfText(String text) {
    const map = {
      '–': '-',
      '—': '-',
      '„': '"',
      '“': '"',
      '”': '"',
      '‚': "'",
      '‘': "'",
      '’': "'",
      '…': '...',
      '€': 'EUR',
    };
    final b = StringBuffer();
    for (final r in text.runes) {
      final ch = String.fromCharCode(r);
      if (map.containsKey(ch)) {
        b.write(map[ch]);
      } else if (r >= 0x20 && r <= 0xFF) {
        b.write(ch);
      } else {
        b.write('?');
      }
    }
    return b.toString().trim();
  }

  static Future<void> sharePdfFile(File file, {String? subject}) => SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      subject: subject,
    ),
  );

  static Future<void> shareImages(ScanDocument doc, {List<ScanPage>? pages}) async {
    final store = DocumentStore.instance;
    final dir = await _exportDir();
    final list = pages ?? doc.pages;
    final base = safeFileName(doc.name);
    final files = <XFile>[];
    for (var i = 0; i < list.length; i++) {
      final name = list.length == 1 ? '$base.jpg' : '${base}_${i + 1}.jpg';
      final copy = await store.pageFile(doc, list[i]).copy(p.join(dir.path, name));
      files.add(XFile(copy.path, mimeType: 'image/jpeg'));
    }
    await SharePlus.instance.share(ShareParams(files: files, subject: doc.name));
  }

  static Future<void> shareText(String text, {String? subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));
}

/// Startet den PDF-Export in einem Isolate. Bewusst eine Top-Level-Funktion:
/// Eine Closure innerhalb einer Methode würde deren gesamten Kontext (z. B.
/// den DocumentStore mit Widget-Listenern) mitschicken, was Dart ablehnt.
Future<void> _writePdfInIsolate(
  List<PdfPageInput> pages,
  String out,
  String title,
  String? password,
) => Isolate.run(() => ExportService.writePdf(pages, out, title, password: password));

/// Eine PDF-Seite: Bild plus optional erkannte Textzeilen.
class PdfPageInput {
  const PdfPageInput(this.imagePath, [this.lines]);
  final String imagePath;
  final List<OcrLine>? lines;
}
