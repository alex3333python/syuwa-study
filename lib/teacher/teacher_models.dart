import '../logic/diagnosis_engine.dart';
import '../logic/language_math_signals.dart';
import '../models/answer_record.dart';
import '../models/lesson.dart';
import '../models/marela_codec.dart';
import '../models/question.dart';
import 'demo_learners.dart';

class TeacherLearnerSnapshot {
  final String id;
  final String displayName;
  final String gradeLabel;
  final String homeLanguage;
  final String profileNote;
  final bool fictional;
  final DiagnosisResult diagnosis;
  final Map<String, int> weakTagCounts;
  final Map<String, int> weakUnitCounts;
  final Map<String, int> weakSectionCounts;
  final Map<String, int> mistakeReasonCounts;
  final List<Map<String, dynamic>> compactAnswers;

  const TeacherLearnerSnapshot({
    required this.id,
    required this.displayName,
    required this.gradeLabel,
    required this.homeLanguage,
    required this.profileNote,
    required this.fictional,
    required this.diagnosis,
    required this.weakTagCounts,
    required this.weakUnitCounts,
    required this.weakSectionCounts,
    required this.mistakeReasonCounts,
    required this.compactAnswers,
  });

  factory TeacherLearnerSnapshot.fromDevice({
    required Map<String, int> weakTagCounts,
    required Map<String, int> weakUnitCounts,
    required Map<String, int> weakSectionCounts,
    required Map<String, int> mistakeReasonCounts,
    DiagnosisResult? diagnosis,
  }) {
    final resolved =
        diagnosis ??
        DiagnosisResult(
          tagCounts: weakTagCounts,
          mistakeReasonCounts: {
            for (final reason in MistakeReason.values)
              if ((mistakeReasonCounts[reason.storageValue] ?? 0) > 0)
                reason: mistakeReasonCounts[reason.storageValue]!,
          },
          weakTags: weakTagCounts.keys.take(5).toList(),
          recommendedLessonIds: const [],
          mostCommonMistakeReason: null,
        );
    return TeacherLearnerSnapshot(
      id: 'device-anonymous',
      displayName: 'この端末の記録（匿名・氏名なし）',
      gradeLabel: '端末内データ',
      homeLanguage: '不明',
      profileNote: '氏名は含みません。コンテストでは架空児童の使用を推奨します。',
      fictional: false,
      diagnosis: resolved,
      weakTagCounts: weakTagCounts,
      weakUnitCounts: weakUnitCounts,
      weakSectionCounts: weakSectionCounts,
      mistakeReasonCounts: mistakeReasonCounts,
      compactAnswers: [
        {
          'note': '端末内の集計のみ（設問全文は保存していません）',
          'languageMathSplit': LanguageMathSignals.fromCounts(
            weakTagCounts: weakTagCounts,
            weakUnitCounts: weakUnitCounts,
            mistakeReasonCounts: mistakeReasonCounts,
          ).evidence,
        },
      ],
    );
  }

  factory TeacherLearnerSnapshot.fromDemo(DemoLearner learner) {
    final diagnosis = learner.diagnosis;
    return TeacherLearnerSnapshot(
      id: learner.id,
      displayName: learner.displayName,
      gradeLabel: learner.gradeLabel,
      homeLanguage: learner.homeLanguage,
      profileNote: learner.profileNote,
      fictional: true,
      diagnosis: diagnosis,
      weakTagCounts: learner.weakTagCounts,
      weakUnitCounts: learner.weakUnitCounts,
      weakSectionCounts: learner.weakSectionCounts,
      mistakeReasonCounts: {
        for (final entry in diagnosis.mistakeReasonCounts.entries)
          entry.key.storageValue: entry.value,
      },
      compactAnswers: [
        for (final record in learner.answerRecords) _compactAnswer(record),
      ],
    );
  }

  LanguageMathSnapshot get languageMath => LanguageMathSignals.fromCounts(
    weakTagCounts: weakTagCounts,
    weakUnitCounts: weakUnitCounts,
    mistakeReasonCounts: mistakeReasonCounts,
  );

  Map<String, dynamic> toGeminiPayload() {
    return {
      'fictional': fictional,
      'learner': {
        'id': id,
        'displayName': displayName,
        'grade': gradeLabel,
        'homeLanguage': homeLanguage,
        'profileNote': profileNote,
      },
      'diagnosis': {
        'weakTags': diagnosis.weakTags,
        'recommendedLessonIds': diagnosis.recommendedLessonIds,
        'mostCommonMistakeReason':
            diagnosis.mostCommonMistakeReason?.storageValue,
        'unitScores': [
          for (final score in diagnosis.unitScores)
            {
              'unitId': score.unitId,
              'label': score.label,
              'correct': score.correct,
              'total': score.total,
              'rate': score.rate,
            },
        ],
        'mistakeReasonCounts': mistakeReasonCounts,
      },
      'history': {
        'weakTagCounts': weakTagCounts,
        'weakUnitCounts': weakUnitCounts,
        'weakSectionCounts': weakSectionCounts,
      },
      'languageMathSplit': {
        'mathStruggleCount': languageMath.mathStruggleCount,
        'languageStruggleCount': languageMath.languageStruggleCount,
        'mathLikelyPrimary': languageMath.mathLikelyPrimary,
        'languageLikelyPrimary': languageMath.languageLikelyPrimary,
        'insufficientData': languageMath.insufficientData,
        'languageExpressions': languageMath.languageExpressions,
        'mathUnits': languageMath.mathUnits,
        'evidence': languageMath.evidence,
        'guidance': languageMath.insufficientData
            ? '記録が少ないので断定せず、追加の診断問題を提案してください。'
            : languageMath.languageLikelyPrimary
            ? '母語や計算はできる一方、日本語の文章題で落とすパターンです。算数学力不足と決めつけないでください。'
            : languageMath.mathLikelyPrimary
            ? '言葉より計算・単元理解の信号が強いです。'
            : '算数と日本語の両方に信号があります。切り分け問題を提案してください。',
      },
      'answers': compactAnswers,
    };
  }

  static Map<String, dynamic> _compactAnswer(AnswerRecord record) {
    final question = record.question;
    return {
      'questionId': question.id,
      'unitId': question.unitId,
      'tags': question.tags,
      'promptSchoolJa': question.promptSchoolJa,
      'promptEasyJa': question.promptEasyJa,
      'promptNative': MarelaCodec.encodeLanguageMap(question.promptNative),
      'correct': record.isCorrect,
      'selectedAnswer': record.selectedAnswer,
      'correctAnswer': question.correctAnswer,
      'mistakeReason': record.mistakeReason?.storageValue,
    };
  }
}

class TeacherAnalysisResult {
  final String mathUnderstanding;
  final String japaneseUnderstanding;
  final List<String> weakMathUnits;
  final List<String> weakJapaneseExpressions;
  final String errorHypothesis;
  final List<String> evidence;
  final List<String> followUpQuestions;
  final List<String> recommendedLearning;
  final String teachingNotes;
  final bool insufficientData;
  final String rawJson;

  const TeacherAnalysisResult({
    required this.mathUnderstanding,
    required this.japaneseUnderstanding,
    required this.weakMathUnits,
    required this.weakJapaneseExpressions,
    required this.errorHypothesis,
    required this.evidence,
    required this.followUpQuestions,
    required this.recommendedLearning,
    required this.teachingNotes,
    required this.insufficientData,
    required this.rawJson,
  });

  factory TeacherAnalysisResult.fromJson(
    Map<String, dynamic> json,
    String raw,
  ) {
    return TeacherAnalysisResult(
      mathUnderstanding: json['mathUnderstanding']?.toString() ?? '',
      japaneseUnderstanding: json['japaneseUnderstanding']?.toString() ?? '',
      weakMathUnits: _strings(json['weakMathUnits']),
      weakJapaneseExpressions: _strings(json['weakJapaneseExpressions']),
      errorHypothesis: json['errorHypothesis']?.toString() ?? '',
      evidence: _strings(json['evidence']),
      followUpQuestions: _strings(json['followUpQuestions']),
      recommendedLearning: _strings(json['recommendedLearning']),
      teachingNotes: json['teachingNotes']?.toString() ?? '',
      insufficientData: json['insufficientData'] == true,
      rawJson: raw,
    );
  }

  static List<String> _strings(dynamic raw) {
    if (raw is! List) return const [];
    return [for (final item in raw) item.toString()];
  }
}

class MaterialGenerateRequest {
  final int grade;
  final String unitId;
  final String mathDifficulty;
  final String japaneseDifficulty;
  final String outputLanguage;
  final int questionCount;
  final List<String> weakVocabulary;
  final TeacherAnalysisResult? analysis;

  const MaterialGenerateRequest({
    required this.grade,
    required this.unitId,
    required this.mathDifficulty,
    required this.japaneseDifficulty,
    required this.outputLanguage,
    required this.questionCount,
    required this.weakVocabulary,
    this.analysis,
  });

  Map<String, dynamic> toJson() {
    return {
      'grade': grade,
      'unitId': unitId,
      'mathDifficulty': mathDifficulty,
      'japaneseDifficulty': japaneseDifficulty,
      'outputLanguage': outputLanguage,
      'questionCount': questionCount,
      'weakVocabulary': weakVocabulary,
      'keepMathConstantWhenOnlyJapaneseChanges': true,
      'analysis': analysis == null
          ? null
          : {
              'mathUnderstanding': analysis!.mathUnderstanding,
              'japaneseUnderstanding': analysis!.japaneseUnderstanding,
              'weakMathUnits': analysis!.weakMathUnits,
              'weakJapaneseExpressions': analysis!.weakJapaneseExpressions,
              'errorHypothesis': analysis!.errorHypothesis,
              'recommendedLearning': analysis!.recommendedLearning,
              'insufficientData': analysis!.insufficientData,
            },
    };
  }
}

class ConvertMaterialRequest {
  final String mimeType;
  final String base64Image;
  final String targetLanguage;

  const ConvertMaterialRequest({
    required this.mimeType,
    required this.base64Image,
    required this.targetLanguage,
  });
}

Lesson lessonFromGeneratedQuestions({
  required String title,
  required String description,
  required List<Question> questions,
}) {
  return Lesson(
    id: 90000,
    levelId: 1,
    type: LessonType.practice,
    title: title,
    description: description,
    completed: false,
    locked: false,
    stars: 0,
    maxStars: 3,
    questions: questions,
  );
}
