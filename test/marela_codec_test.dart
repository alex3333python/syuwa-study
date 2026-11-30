import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_syuwa/data/diagnostic_questions.dart';
import 'package:flutter_syuwa/models/lesson.dart';
import 'package:flutter_syuwa/models/marela_codec.dart';

void main() {
  test('question JSON round-trips a diagnostic item', () {
    final original = diagnosticQuestions.first;
    final encoded = MarelaCodec.encodeQuestion(original);
    final decoded = MarelaCodec.decodeQuestion(encoded);

    expect(decoded.id, original.id);
    expect(decoded.unitId, original.unitId);
    expect(decoded.promptSchoolJa, original.promptSchoolJa);
    expect(decoded.promptEasyJa, original.promptEasyJa);
    expect(decoded.choices, original.choices);
    expect(decoded.correctAnswer, original.correctAnswer);
    expect(decoded.tags, original.tags);
    expect(decoded.promptNative.length, original.promptNative.length);
  });

  test('reviewed bundle rejects missing lesson', () {
    expect(
      () => MarelaCodec.decodeBundle({'format': MarelaCodec.formatName}),
      throwsA(isA<FormatException>()),
    );
  });

  test('lesson bundle round-trips for teacher import', () {
    final lesson = Lesson(
      id: 42,
      levelId: 1,
      title: '確認済みわり算',
      description: '教師確認',
      completed: false,
      locked: false,
      stars: 0,
      maxStars: 3,
      questions: [diagnosticQuestions.first],
    );
    final bundle = MarelaCodec.encodeBundle(
      lesson: lesson,
      reviewedByTeacher: true,
    );
    expect(bundle['reviewedByTeacher'], isTrue);
    final decoded = MarelaCodec.decodeBundle(bundle);
    expect(decoded.title, '確認済みわり算');
    expect(decoded.questions.single.id, diagnosticQuestions.first.id);
  });

  test('normalize fills missing choices without changing a complete item', () {
    final original = diagnosticQuestions.first;
    final normalized = MarelaCodec.normalizeQuestion(original);
    expect(normalized.choices, original.choices);
    expect(normalized.correctAnswer, original.correctAnswer);
    expect(normalized.promptSchoolJa, original.promptSchoolJa);

    final thin = MarelaCodec.decodeQuestion({
      'id': 0,
      'promptEasyJa': '12を3つに分けます。1つはいくつですか。',
      'choices': ['4'],
      'correctAnswer': 0,
    });
    final filled = MarelaCodec.normalizeQuestion(thin);
    expect(filled.id, 1);
    expect(filled.choices.length, greaterThanOrEqualTo(2));
    expect(filled.promptSchoolJa, isNotEmpty);
  });
}
