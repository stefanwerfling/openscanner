import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Kinds of AI text recognition errors; the UI shows a localized message.
enum AiOcrError {
  noConnection,
  connection,
  emptyResponse,
  noText,
  unauthorized,
  forbidden,
  notFound,
  rateLimited,
  server,
  request,
}

/// Error of the AI text recognition. [detail] is extra information from the
/// server (e.g. its error message), [statusCode] the HTTP status.
class AiOcrException implements Exception {
  const AiOcrException(this.kind, {this.statusCode, this.detail});

  final AiOcrError kind;
  final int? statusCode;
  final String? detail;

  @override
  String toString() => [
    'AiOcrException(${kind.name}${statusCode == null ? '' : ', $statusCode'})',
    ?detail,
  ].join(': ');
}

/// Settings for the AI text recognition (without the key itself).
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

  /// The user agreed that page images may be sent.
  bool consentGiven;

  String get host => Uri.tryParse(baseUrl)?.host ?? baseUrl;

  Map<String, dynamic> toJson() => {
    'baseUrl': baseUrl,
    'model': model,
    'consentGiven': consentGiven,
  };
}

/// Text recognition via an OpenAI-compatible API (OpenAI, but also e.g.
/// Ollama or LM Studio). Only used when explicitly requested.
///
/// The API key is kept in the operating system's secure storage
/// (Android: Keystore, iOS: Keychain), the other settings in a JSON file.
class AiOcrService {
  AiOcrService._();

  static const _keyName = 'openai_api_key';
  static const _storage = FlutterSecureStorage();
  static const _timeout = Duration(seconds: 180);

  static const prompt =
      'Transcribe all text in this image exactly, including handwritten text. '
      'Keep line breaks, paragraphs and lists. Do not correct spelling and do not '
      'translate anything. Mark illegible parts with [?]. '
      'Output only the transcribed text, without introduction or comment.';

  // --- Key ------------------------------------------------------------------

  static Future<String?> apiKey() async {
    final key = await _storage.read(key: _keyName);
    return (key == null || key.isEmpty) ? null : key;
  }

  static Future<void> setApiKey(String key) => _storage.write(key: _keyName, value: key.trim());

  static Future<void> deleteApiKey() => _storage.delete(key: _keyName);

  // --- Settings -------------------------------------------------------------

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

  /// Returns the IDs of the available models (also verifies the key).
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
      throw const AiOcrException(AiOcrError.noConnection);
    } finally {
      if (client == null) c.close();
    }
  }

  /// Sends the JPEG [image] and returns the recognized text.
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
      throw const AiOcrException(AiOcrError.noConnection);
    } on http.ClientException catch (e) {
      throw AiOcrException(AiOcrError.connection, detail: e.message);
    } finally {
      if (client == null) c.close();
    }
  }

  /// Extracts the text from a chat completions response.
  static String parseCompletion(String body) {
    final data = jsonDecode(body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw const AiOcrException(AiOcrError.emptyResponse);
    }
    final message = (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>?;
    final content = message?['content'];
    final text = switch (content) {
      final String s => s,
      // Some servers return the content as a list of parts.
      final List<dynamic> parts =>
        parts.whereType<Map<String, dynamic>>().map((e) => e['text'] as String? ?? '').join(),
      _ => '',
    };
    if (text.trim().isEmpty) {
      final refusal = message?['refusal'] as String?;
      throw AiOcrException(AiOcrError.noText, detail: refusal);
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
    final kind = switch (res.statusCode) {
      401 => AiOcrError.unauthorized,
      403 => AiOcrError.forbidden,
      404 => AiOcrError.notFound,
      429 => AiOcrError.rateLimited,
      >= 500 => AiOcrError.server,
      _ => AiOcrError.request,
    };
    throw AiOcrException(kind, statusCode: res.statusCode, detail: detail);
  }
}
