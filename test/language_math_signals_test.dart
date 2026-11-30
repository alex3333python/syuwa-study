import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_syuwa/logic/language_math_signals.dart';
import 'package:flutter_syuwa/teacher/demo_learners.dart';
import 'package:flutter_syuwa/teacher/gemini_prompts.dart';
import 'package:flutter_syuwa/teacher/teacher_models.dart';

void main() {
  test('Lucas pattern flags Japanese wording over calculation', () {
    final snapshot = TeacherLearnerSnapshot.fromDemo(demoLearnerLucas);
    final split = snapshot.languageMath;

    expect(split.insufficientData, isFalse);
    expect(split.languageStruggleCount, greaterThan(split.mathStruggleCount));
    expect(split.languageLikelyPrimary, isTrue);
  });

  test('Mai pattern flags math remainder more than wording', () {
    final snapshot = TeacherLearnerSnapshot.fromDemo(demoLearnerMai);
    expect(snapshot.languageMath.mathLikelyPrimary, isTrue);
  });

  test('Gemini payload keeps math and language split evidence', () {
    final payload = TeacherLearnerSnapshot.fromDemo(
      demoLearnerLucas,
    ).toGeminiPayload();
    final split = payload['languageMathSplit'] as Map<String, dynamic>;
    expect(split['languageLikelyPrimary'], isTrue);
    expect(split['mathLikelyPrimary'], isFalse);
    expect((split['evidence'] as List).isNotEmpty, isTrue);
  });

  test('GitHub Pages cannot reach a local HTTP proxy', () {
    final pages = Uri.parse('https://alex3333python.github.io/syuwa-study/');
    expect(
      pagesCannotReachHttpProxy(pages, 'http://127.0.0.1:8787'),
      isTrue,
    );
    expect(
      pagesCannotReachHttpProxy(pages, 'https://demo.example.com'),
      isFalse,
    );
    expect(
      pagesCannotReachHttpProxy(
        Uri.parse('http://localhost:8080/'),
        'http://127.0.0.1:8787',
      ),
      isFalse,
    );
  });

  test('sparse records stay non-assertive', () {
    final split = LanguageMathSignals.fromCounts(
      weakTagCounts: {'word_problem': 1},
      weakUnitCounts: {'division': 1},
    );
    expect(split.insufficientData, isTrue);
    expect(split.languageLikelyPrimary, isFalse);
    expect(split.mathLikelyPrimary, isFalse);
  });
}
