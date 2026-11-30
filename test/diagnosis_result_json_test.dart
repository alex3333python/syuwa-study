import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_syuwa/logic/diagnosis_engine.dart';
import 'package:flutter_syuwa/models/answer_record.dart';
import 'package:flutter_syuwa/teacher/demo_learners.dart';

void main() {
  test('diagnosis JSON round-trips unit scores and mistake reasons', () {
    final original = demoLearnerLucas.diagnosis;
    final restored = DiagnosisResult.fromJson(original.toJson());

    expect(restored.weakTags, original.weakTags);
    expect(restored.recommendedLessonIds, original.recommendedLessonIds);
    expect(restored.mostCommonMistakeReason, original.mostCommonMistakeReason);
    expect(restored.unitScores.length, original.unitScores.length);
    expect(
      restored.mistakeReasonCounts[MistakeReason.wording],
      original.mistakeReasonCounts[MistakeReason.wording],
    );
  });
}
