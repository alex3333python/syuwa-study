import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/lesson.dart';
import '../models/question.dart';
import 'gemini_prompts.dart';
import 'gemini_proxy_client.dart';
import 'teacher_models.dart';

/// Teacher-only Gemini access.
///
/// On GitHub Pages the local HTTP proxy is blocked, so this client can call
/// Google's HTTPS API with a key typed into the adult screen (never committed).
class TeacherGemini {
  TeacherGemini({
    required this.proxyUrl,
    required this.useBrowserKey,
    this.browserApiKey = '',
    this.model = 'gemini-2.5-flash',
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String proxyUrl;
  final bool useBrowserKey;
  final String browserApiKey;
  final String model;
  final http.Client _http;

  GeminiProxyClient get _proxy => GeminiProxyClient(baseUrl: proxyUrl);

  Future<void> ready() async {
    if (useBrowserKey) {
      if (browserApiKey.trim().isEmpty) {
        throw const GeminiProxyException(
          'Gemini APIキーを入力してください。Google AI Studio で発行できます。',
        );
      }
      return;
    }
    await _proxy.health();
  }

  Future<TeacherAnalysisResult> analyze(TeacherLearnerSnapshot snapshot) async {
    if (!useBrowserKey) return _proxy.analyze(snapshot);
    final body = await _generateJson(
      system: teacherAnalysisSystemPrompt,
      userText: jsonEncode(snapshot.toGeminiPayload()),
    );
    return TeacherAnalysisResult.fromJson(body, jsonEncode(body));
  }

  Future<Lesson> generate(MaterialGenerateRequest request) async {
    if (!useBrowserKey) return _proxy.generate(request);
    final body = await _generateJson(
      system: teacherGenerateSystemPrompt,
      userText: jsonEncode(request.toJson()),
    );
    return GeminiProxyClient.lessonFromResponse(body);
  }

  Future<Question> convert(ConvertMaterialRequest request) async {
    if (!useBrowserKey) return _proxy.convert(request);
    final body = await _generateJson(
      system: teacherConvertSystemPrompt,
      userText: jsonEncode({
        'targetLanguage': request.targetLanguage,
        'instruction':
            '画像の算数プリントを読み取り、数学的内容を変えずに指定言語へ変換した Marela 問題JSONを返してください。',
      }),
      imageMimeType: request.mimeType,
      imageBase64: request.base64Image,
    );
    return GeminiProxyClient.questionFromResponse(body);
  }

  Future<Map<String, dynamic>> _generateJson({
    required String system,
    required String userText,
    String? imageMimeType,
    String? imageBase64,
  }) async {
    final userParts = <Map<String, dynamic>>[
      {'text': userText},
    ];
    if (imageBase64 != null && imageMimeType != null) {
      userParts.add({
        'inline_data': {'mime_type': imageMimeType, 'data': imageBase64},
      });
    }

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    final response = await _http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': browserApiKey.trim(),
          },
          body: jsonEncode({
            'system_instruction': {
              'parts': [
                {'text': system},
              ],
            },
            'contents': [
              {'role': 'user', 'parts': userParts},
            ],
            'generationConfig': {
              'temperature': 0.3,
              'responseMimeType': 'application/json',
            },
          }),
        )
        .timeout(const Duration(seconds: 90));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GeminiProxyException(
        'Gemini API error (${response.statusCode}): ${_safeError(response.body)}',
      );
    }

    final decoded = jsonDecode(response.body);
    final text = _extractText(decoded);
    return _asJsonObject(text);
  }

  String _extractText(dynamic decoded) {
    if (decoded is! Map) return '';
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) return '';
    final content = candidates.first['content'];
    if (content is! Map) return '';
    final parts = content['parts'];
    if (parts is! List) return '';
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] != null) {
        buffer.write(part['text']);
      }
    }
    return buffer.toString();
  }

  Map<String, dynamic> _asJsonObject(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const GeminiProxyException('Gemini から空の応答が返りました。');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      final start = trimmed.indexOf('{');
      final end = trimmed.lastIndexOf('}');
      if (start == -1 || end <= start) {
        throw const GeminiProxyException('Gemini 応答を JSON として解析できませんでした。');
      }
      decoded = jsonDecode(trimmed.substring(start, end + 1));
    }
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw const GeminiProxyException('Gemini 応答がオブジェクトではありません。');
  }

  String _safeError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        return decoded['error']['message']?.toString() ?? 'unknown';
      }
    } catch (_) {}
    return 'request failed';
  }
}
