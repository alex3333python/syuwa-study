import 'dart:convert';

import 'package:http/http.dart' as http;

class GeminiBackendException implements Exception {
  final String message;
  const GeminiBackendException(this.message);

  @override
  String toString() => message;
}

class GeminiBackend {
  GeminiBackend({
    required this.apiKey,
    this.model = 'gemini-2.5-flash',
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _http;

  Future<Map<String, dynamic>> analyze(Map<String, dynamic> payload) {
    return _generateJson(
      system: _analysisSystem,
      userText: jsonEncode(payload),
    );
  }

  Future<Map<String, dynamic>> generate(Map<String, dynamic> payload) {
    return _generateJson(
      system: _generateSystem,
      userText: jsonEncode(payload),
    );
  }

  Future<Map<String, dynamic>> convert({
    required Map<String, dynamic> payload,
    required String mimeType,
    required String imageBase64,
  }) {
    return _generateJson(
      system: _convertSystem,
      userText: jsonEncode({
        ...payload,
        'instruction':
            '画像の算数プリントを読み取り、数学的内容を変えずに指定言語へ変換した Marela 問題JSONを返してください。',
      }),
      imageMimeType: mimeType,
      imageBase64: imageBase64,
    );
  }

  Future<Map<String, dynamic>> _generateJson({
    required String system,
    required String userText,
    String? imageMimeType,
    String? imageBase64,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw const GeminiBackendException(
        'GEMINI_API_KEY が未設定です。server 起動前に環境変数へ設定してください。',
      );
    }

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
            'x-goog-api-key': apiKey,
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
        .timeout(const Duration(seconds: 75));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GeminiBackendException(
        'Gemini API error (${response.statusCode}): ${_safeError(response.body)}',
      );
    }

    final decoded = jsonDecode(response.body);
    final text = _extractText(decoded);
    return parseJsonObject(text);
  }

  static Map<String, dynamic> parseJsonObject(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const GeminiBackendException('Gemini から空の応答が返りました。');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      final start = trimmed.indexOf('{');
      final end = trimmed.lastIndexOf('}');
      if (start == -1 || end <= start) {
        throw const GeminiBackendException('Gemini 応答を JSON として解析できませんでした。');
      }
      decoded = jsonDecode(trimmed.substring(start, end + 1));
    }
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw const GeminiBackendException('Gemini 応答がオブジェクトではありません。');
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

const _analysisSystem = '''
あなたは外国につながる小学生（3〜5年）の算数と日本語を支援する教育分析者です。
対象は成人教師のみです。児童の個人情報を増やさず、渡された学習記録だけを根拠にしてください。
データはコンテスト用の架空児童、または端末上の匿名履歴です。

必ず次を切り分けて評価してください。
- 算数の理解状況
- 日本語（学校日本語・教科特有表現）の理解状況

母語や計算には正解し、日本語の文章題だけ不正解なら、算数学力不足と断定せず日本語表現のつまずきを仮説として示してください。
情報が足りないときは insufficientData を true にし、断定せず追加の診断問題を提案してください。

出力は次のJSONのみ。
{
  "mathUnderstanding": "string",
  "japaneseUnderstanding": "string",
  "weakMathUnits": ["string"],
  "weakJapaneseExpressions": ["string"],
  "errorHypothesis": "string",
  "evidence": ["string"],
  "followUpQuestions": ["string"],
  "recommendedLearning": ["string"],
  "teachingNotes": "string",
  "insufficientData": false
}
日本語で書いてください。
''';

const _generateSystem = '''
あなたは Marela の教材ライターです。成人教師が確認する個別最適化教材を JSON で作ります。

Marela の Question 形式に合わせてください。
- promptSchoolJa, promptEasyJa, promptNative (portuguese, tagalog, vietnamese)
- choices (4つ), correctAnswer (0-based index)
- explanationEasyJa, explanationNative
- formulaExplanation
- languagePoint
- equationHint, thinkingHint, visualHint （段階的ヒント）
- vocabularyEntries: [{term, reading, simpleJapanese, translations:{portuguese,tagalog,vietnamese}, exampleSentence}]
- tags, unitId, type: "multiple-choice"

重要な制約:
- 算数の難易度と日本語の難易度は独立。
- japaneseDifficulty だけが変わる場合、数値・数式・正答・数学的思考の難易度は変えない。promptEasyJa と promptSchoolJa の言い回しだけ変える。
- keepMathConstantWhenOnlyJapaneseChanges が true のときは、同じ数値セットを使う。
- 苦手語彙は vocabularyEntries と段階的ヒントで支える。計算そのものを簡単にしすぎない。
- 小学3〜5年の範囲を守る。
- choices は必ず4つ。correctAnswer は 0〜3。
- 問題文・語彙解説・ヒント3段・正答・解説を必ず含める。

出力JSON:
{
  "title": "string",
  "description": "string",
  "lesson": {
    "id": 90000,
    "levelId": 1,
    "type": "practice",
    "title": "string",
    "description": "string",
    "completed": false,
    "locked": false,
    "stars": 0,
    "maxStars": 3,
    "questions": [ Question, ... ],
    "steps": []
  }
}
''';

const _convertSystem = '''
あなたは算数プリントの言語変換者です。
画像から問題を読み取り、数学的内容（数値、演算、正答、難易度）は変更せず、言語障壁だけを下げます。

数値・演算・正答は画像と一致させてください。言葉だけ変えます。
targetLanguage に応じて主表示を変えつつ、次をすべて埋めてください。
- 学校日本語 promptSchoolJa
- やさしい日本語 promptEasyJa
- ポルトガル語・タガログ語・ベトナム語 promptNative
- equationHint, thinkingHint, visualHint
- vocabularyEntries
- explanationEasyJa と explanationNative

出力JSON:
{
  "question": { Marela Question object }
}
''';
