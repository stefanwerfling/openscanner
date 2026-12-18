import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Access to the camera scanner and image import.
///
/// On Android/iOS the native scanner (ML Kit or VisionKit) handles edge
/// detection and cropping. On desktop systems only image import is
/// available.
class ScanService {
  static bool get cameraSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Starts the camera scanner. Returns an empty list if cancelled.
  static Future<List<String>> scanWithCamera({int maxPages = 100}) async {
    final result = await CunningDocumentScanner.scanDocuments(
      noOfPages: maxPages,
      scannerSource: ScannerSource.camera,
      output: ScanOutput.images,
      androidScannerMode: AndroidScannerMode.full,
    );
    return result?.images.toList() ?? const [];
  }

  /// Imports images. On mobile devices with a cropping tool.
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
