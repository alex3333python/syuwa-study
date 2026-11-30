import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/lesson.dart';
import '../models/marela_codec.dart';
import '../models/question.dart';
import 'teacher_models.dart';

class GeminiProxyException implements Exception {
  final String message;
  const GeminiProxyException(this.message);

  @override
  String toString() => message;
}

/// Talks only to the local teacher proxy. The Gemini API key never enters this client.
class GeminiProxyClient {
  GeminiProxyClient({required this.baseUrl, http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;

  Uri _uri(String path) {
    final normalized = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$normalized$path');
  }

  Future<void> health() async {
    final response = await _http
        .get(_uri('/health'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw const GeminiProxyException('教師向けAIサーバーに接続できません。');
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['hasApiKey'] == false) {
        throw const GeminiProxyException(
          'GEMINI_API_KEY がサーバーに設定されていません。環境変数に入れて server を再起動してください。',
        );
      }
    } on GeminiProxyException {
      rethrow;
    } catch (_) {
      // Health payload is optional; a 200 is enough to proceed.
    }
  }

  Future<TeacherAnalysisResult> analyze(TeacherLearnerSnapshot snapshot) async {
    final body = await _post('/v1/analyze', snapshot.toGeminiPayload());
    return TeacherAnalysisResult.fromJson(body, jsonEncode(body));
  }

  Future<Lesson> generate(MaterialGenerateRequest request) async {
    return lessonFromResponse(await _post('/v1/generate', request.toJson()));
  }

  Future<Question> convert(ConvertMaterialRequest request) async {
    return questionFromResponse(
      await _post('/v1/convert', {
        'mimeType': request.mimeType,
        'imageBase64': request.base64Image,
        'targetLanguage': request.targetLanguage,
      }),
    );
  }

  static Lesson lessonFromResponse(Map<String, dynamic> body) {
    final lessonRaw = body['lesson'];
    if (lessonRaw is Map<String, dynamic>) {
      return MarelaCodec.normalizeImportedLesson(
        MarelaCodec.decodeLesson(lessonRaw),
      );
    }
    if (lessonRaw is Map) {
      return MarelaCodec.normalizeImportedLesson(
        MarelaCodec.decodeLesson(Map<String, dynamic>.from(lessonRaw)),
      );
    }
    final questionsRaw = body['questions'];
    if (questionsRaw is List) {
      final questions = [
        for (final item in questionsRaw)
          if (item is Map)
            MarelaCodec.decodeQuestion(
              item is Map<String, dynamic>
                  ? item
                  : Map<String, dynamic>.from(item),
            ),
      ];
      return MarelaCodec.normalizeImportedLesson(
        lessonFromGeneratedQuestions(
          title: body['title']?.toString() ?? '教師作成の個別教材',
          description: body['description']?.toString() ?? '',
          questions: questions,
        ),
      );
    }
    throw const GeminiProxyException('教材JSONを読み取れませんでした。');
  }

  static Question questionFromResponse(Map<String, dynamic> body) {
    final questionRaw = body['question'];
    Map<String, dynamic>? raw;
    if (questionRaw is Map<String, dynamic>) {
      raw = questionRaw;
    } else if (questionRaw is Map) {
      raw = Map<String, dynamic>.from(questionRaw);
    } else if (body['promptSchoolJa'] != null || body['promptEasyJa'] != null) {
      raw = body;
    }
    if (raw == null) {
      throw const GeminiProxyException('変換結果の問題JSONを読み取れませんでした。');
    }
    return MarelaCodec.normalizeQuestion(MarelaCodec.decodeQuestion(raw));
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _http
          .post(
            _uri(path),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 90));
      final decoded = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded is Map && decoded['error'] != null
            ? decoded['error'].toString()
            : '教師向けAIサーバーがエラーを返しました（${response.statusCode}）。';
        throw GeminiProxyException(message);
      }
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      throw const GeminiProxyException('サーバー応答がJSONオブジェクトではありません。');
    } on GeminiProxyException {
      rethrow;
    } catch (error) {
      throw GeminiProxyException(
        '教師向けAIサーバーに接続できません。server を起動し、APIキーをサーバー側に設定してください。($error)',
      );
    }
  }
}
