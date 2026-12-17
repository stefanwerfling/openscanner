import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Fehler der KI-Texterkennung mit verständlicher Meldung.
class AiOcrException implements Exception {
  const AiOcrException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Einstellungen für die KI-Texterkennung (ohne den Schlüssel selbst).
class AiSettings {
  AiSettings({this.baseUrl = defaultBaseUrl, this.model = defaultModel, this.consentGiven = false});

  factory AiSettings.fromJson(Map<String, dynamic> json) => AiSettings(
    baseUrl: json['baseUrl'] as String? ?? defaultBaseUrl,
    model: json['model'] as String? ?? defaultModel,
    consentGiven: json['consentGiven'] as bool? ?? false,
  );

  static const defaultBaseUrl = 'https://api.openai.com/v1';
  static const defaultModel = 'gpt-5.5';

  String baseUrl;
  String model;

  /// Nutzer hat zugestimmt, dass Seitenbilder gesendet werden dürfen.
  bool consentGiven;

  String get host => Uri.tryParse(baseUrl)?.host ?? baseUrl;

  Map<String, dynamic> toJson() => {
    'baseUrl': baseUrl,
    'model': model,
    'consentGiven': consentGiven,
  };
}

/// Texterkennung über eine OpenAI-kompatible API (OpenAI, aber z. B. auch
/// Ollama oder LM Studio). Wird nur auf ausdrücklichen Wunsch genutzt.
///
/// Der API-Schlüssel liegt im sicheren Speicher des Betriebssystems
/// (Android: Keystore, iOS: Schlüsselbund), die übrigen Einstellungen in
/// einer JSON-Datei.
class AiOcrService {
  AiOcrService._();

  static const _keyName = 'openai_api_key';
  static const _storage = FlutterSecureStorage();
  static const _timeout = Duration(seconds: 180);

  static const prompt =
      'Transkribiere den gesamten Text auf diesem Bild exakt, auch handschriftlichen Text. '
      'Behalte Zeilenumbrüche, Absätze und Aufzählungen bei. Korrigiere keine Rechtschreibung '
      'und übersetze nichts. Markiere unleserliche Stellen mit [?]. '
      'Gib ausschließlich den transkribierten Text aus, ohne Einleitung oder Kommentar.';

  // --- Schlüssel ------------------------------------------------------------

  static Future<String?> apiKey() async {
    final key = await _storage.read(key: _keyName);
    return (key == null || key.isEmpty) ? null : key;
  }

  static Future<void> setApiKey(String key) => _storage.write(key: _keyName, value: key.trim());

  static Future<void> deleteApiKey() => _storage.delete(key: _keyName);

  // --- Einstellungen --------------------------------------------------------

  static Future<File> _settingsFile() async =>
      File(p.join((await getApplicationSupportDirectory()).path, 'ai_settings.json'));

  static Future<AiSettings> loadSettings() async {
    try {
      final f = await _settingsFile();
      if (await f.exists()) {
        return AiSettings.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      }
    } catch (_) {}
    return AiSettings();
  }

  static Future<void> saveSettings(AiSettings settings) async {
    final f = await _settingsFile();
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(settings.toJson()));
  }

  // --- API ------------------------------------------------------------------

  static Uri _endpoint(String baseUrl, String path) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/$path');
  }

  static Map<String, String> _headers(String? key) => {
    'Content-Type': 'application/json',
    if (key != null && key.isNotEmpty) 'Authorization': 'Bearer $key',
  };

  /// Liefert die IDs der verfügbaren Modelle (prüft zugleich den Schlüssel).
  static Future<List<String>> listModels({
    required String baseUrl,
    required String? key,
    http.Client? client,
  }) async {
    final c = client ?? http.Client();
    try {
      final res = await c
          .get(_endpoint(baseUrl, 'models'), headers: _headers(key))
          .timeout(const Duration(seconds: 30));
      _check(res);
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final ids =
          (data['data'] as List<dynamic>? ?? [])
              .map((e) => (e as Map<String, dynamic>)['id'] as String)
              .toList()
            ..sort();
      return ids;
    } on SocketException {
      throw const AiOcrException('Keine Verbindung zum Server.');
    } finally {
      if (client == null) c.close();
    }
  }

  /// Sendet das JPEG [image] und gibt den erkannten Text zurück.
  static Future<String> transcribe(
    File image, {
    required AiSettings settings,
    required String? key,
    http.Client? client,
  }) async {
    final dataUrl = 'data:image/jpeg;base64,${base64Encode(await image.readAsBytes())}';
    final body = jsonEncode({
      'model': settings.model,
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {'url': dataUrl, 'detail': 'high'},
            },
          ],
        },
      ],
    });
    final c = client ?? http.Client();
    try {
      final res = await c
          .post(_endpoint(settings.baseUrl, 'chat/completions'), headers: _headers(key), body: body)
          .timeout(_timeout);
      _check(res);
      return parseCompletion(utf8.decode(res.bodyBytes));
    } on SocketException {
      throw const AiOcrException('Keine Verbindung zum Server.');
    } on http.ClientException catch (e) {
      throw AiOcrException('Verbindungsfehler: ${e.message}');
    } finally {
      if (client == null) c.close();
    }
  }

  /// Liest den Text aus einer Chat-Completions-Antwort.
  static String parseCompletion(String body) {
    final data = jsonDecode(body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw const AiOcrException('Leere Antwort vom Server.');
    }
    final message = (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>?;
    final content = message?['content'];
    final text = switch (content) {
      final String s => s,
      // Manche Server liefern den Inhalt als Liste von Teilen.
      final List<dynamic> parts =>
        parts.whereType<Map<String, dynamic>>().map((e) => e['text'] as String? ?? '').join(),
      _ => '',
    };
    if (text.trim().isEmpty) {
      final refusal = message?['refusal'] as String?;
      throw AiOcrException(refusal ?? 'Das Modell hat keinen Text geliefert.');
    }
    return text.trim();
  }

  static void _check(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    String? detail;
    try {
      final err = (jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>)['error'];
      detail = err is Map<String, dynamic> ? err['message'] as String? : err?.toString();
    } catch (_) {}
    final msg = switch (res.statusCode) {
      401 => 'API-Schlüssel ungültig oder fehlt.',
      403 => 'Kein Zugriff auf dieses Modell bzw. diese Funktion.',
      404 => 'Modell oder Adresse nicht gefunden – Einstellungen prüfen.',
      429 => 'Rate-Limit erreicht oder Guthaben aufgebraucht.',
      >= 500 => 'Der Server hat einen Fehler gemeldet (${res.statusCode}).',
      _ => 'Anfrage fehlgeschlagen (${res.statusCode}).',
    };
    throw AiOcrException(detail == null ? msg : '$msg\n$detail');
  }
}
