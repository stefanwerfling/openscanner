import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Allgemeine App-Einstellungen (als JSON im Support-Verzeichnis).
class AppSettings {
  AppSettings({this.liveScanner = true});

  factory AppSettings.fromJson(Map<String, dynamic> json) =>
      AppSettings(liveScanner: json['liveScanner'] as bool? ?? true);

  /// Eigener Live-Scanner (automatische Aufnahme, Duplikaterkennung) statt
  /// des Google-/Apple-Scanners.
  bool liveScanner;

  Map<String, dynamic> toJson() => {'liveScanner': liveScanner};

  static Future<File> _file() async =>
      File(p.join((await getApplicationSupportDirectory()).path, 'app_settings.json'));

  static Future<AppSettings> load() async {
    try {
      final f = await _file();
      if (await f.exists()) {
        return AppSettings.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      }
    } catch (_) {}
    return AppSettings();
  }

  Future<void> save() async {
    final f = await _file();
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(toJson()));
  }
}
