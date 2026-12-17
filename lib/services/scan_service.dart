import 'dart:io';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:image_picker/image_picker.dart';

/// Zugriff auf Kamera-Scanner und Bildimport.
///
/// Auf Android/iOS übernimmt der native Scanner (ML Kit bzw. VisionKit)
/// Kantenerkennung und Zuschnitt. Auf Desktop-Systemen steht nur der
/// Bildimport zur Verfügung.
class ScanService {
  static bool get cameraSupported => Platform.isAndroid || Platform.isIOS;

  /// Startet den Kamera-Scanner. Liefert eine leere Liste bei Abbruch.
  static Future<List<String>> scanWithCamera({int maxPages = 100}) async {
    final result = await CunningDocumentScanner.scanDocuments(
      noOfPages: maxPages,
      scannerSource: ScannerSource.camera,
      output: ScanOutput.images,
      androidScannerMode: AndroidScannerMode.full,
    );
    return result?.images.toList() ?? const [];
  }

  /// Importiert Bilder. Auf Mobilgeräten mit Zuschnitt-Werkzeug.
  static Future<List<String>> importImages() async {
    if (cameraSupported) {
      final result = await CunningDocumentScanner.scanDocuments(
        scannerSource: ScannerSource.gallery,
        output: ScanOutput.images,
      );
      return result?.images.toList() ?? const [];
    }
    final files = await ImagePicker().pickMultiImage();
    return files.map((f) => f.path).toList();
  }

  static Future<void> cleanup() async {
    if (cameraSupported) {
      try {
        await CunningDocumentScanner.cleanCache();
      } catch (_) {}
    }
  }
}
