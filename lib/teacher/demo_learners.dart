import '../data/diagnostic_questions.dart';
import '../logic/diagnosis_engine.dart';
import '../models/answer_record.dart';
import '../models/question.dart';

/// Contest-only fictional learners. No real student data.
class DemoLearner {
  final String id;
  final String displayName;
  final String gradeLabel;
  final String homeLanguage;
  final String profileNote;
  final List<AnswerRecord> answerRecords;
  final Map<String, int> extraWeakTagCounts;
  final Map<String, int> extraWeakUnitCounts;
  final Map<String, int> extraWeakSectionCounts;

  const DemoLearner({
    required this.id,
    required this.displayName,
    required this.gradeLabel,
    required this.homeLanguage,
    required this.profileNote,
    required this.answerRecords,
    this.extraWeakTagCounts = const {},
    this.extraWeakUnitCounts = const {},
    this.extraWeakSectionCounts = const {},
  });

  List<Question> get wrongQuestions => [
    for (final record in answerRecords)
      if (!record.isCorrect) record.question,
  ];

  DiagnosisResult get diagnosis =>
      DiagnosisEngine.analyze(wrongQuestions, answerRecords);

  Map<String, int> get weakTagCounts {
    final counts = Map<String, int>.from(extraWeakTagCounts);
    for (final question in wrongQuestions) {
      for (final tag in question.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    return counts;
  }

  Map<String, int> get weakUnitCounts {
    final counts = Map<String, int>.from(extraWeakUnitCounts);
    for (final question in wrongQuestions) {
      final unitId = question.unitId.trim();
      if (unitId.isEmpty) continue;
      counts[unitId] = (counts[unitId] ?? 0) + 1;
    }
    return counts;
  }

  Map<String, int> get weakSectionCounts => extraWeakSectionCounts;
}

AnswerRecord _mark(
  Question question, {
  required bool correct,
  MistakeReason? reason,
}) {
  final wrongIndex = (question.correctAnswer + 1) % question.choices.length;
  return AnswerRecord(
    question: question,
    selectedAnswer: correct ? question.correctAnswer : wrongIndex,
    isCorrect: correct,
    mistakeReason: correct ? null : reason,
  );
}

Question _byId(int id) {
  return diagnosticQuestions.firstWhere((question) => question.id == id);
}

/// 計算や母語の文章題はできるが、学校日本語の文章題でつまずく架空の児童。
final demoLearnerLucas = DemoLearner(
  id: 'lucas',
  displayName: 'Lucas（架空）',
  gradeLabel: '小学3年',
  homeLanguage: 'ポルトガル語',
  profileNote: '母語と計算は安定。学校日本語の「等しく分ける」「ずつ」を含む文章題だけを落とすパターン。',
  answerRecords: [
    _mark(_byId(1001), correct: false, reason: MistakeReason.wording),
    _mark(_byId(1002), correct: false, reason: MistakeReason.wording),
    _mark(_byId(1003), correct: true),
    _mark(_byId(1004), correct: false, reason: MistakeReason.askedMeaning),
    _mark(_byId(1005), correct: true),
    _mark(_byId(1006), correct: true),
    _mark(_byId(1007), correct: true),
    _mark(_byId(1008), correct: true),
    _mark(_byId(1009), correct: true),
    _mark(_byId(1010), correct: true),
  ],
  extraWeakTagCounts: {
    'school_japanese_equally': 3,
    'school_japanese_each': 2,
    'word_problem': 3,
  },
  extraWeakUnitCounts: {'division': 3, 'remainder': 1},
  extraWeakSectionCounts: {'7': 3, '8': 2},
);

/// やさしい日本語でも、あまりのあるわり算の数学的判断につまずく架空の児童。
final demoLearnerMai = DemoLearner(
  id: 'mai',
  displayName: 'Mai（架空）',
  gradeLabel: '小学3年',
  homeLanguage: 'やさしい日本語',
  profileNote: '言葉の意味は取れているが、あまりを切り上げる場面の判断が不安定。',
  answerRecords: [
    _mark(_byId(1001), correct: true),
    _mark(_byId(1002), correct: true),
    _mark(_byId(1003), correct: false, reason: MistakeReason.calculation),
    _mark(_byId(1004), correct: false, reason: MistakeReason.calculation),
    _mark(_byId(1005), correct: true),
    _mark(_byId(1006), correct: true),
    _mark(_byId(1007), correct: true),
    _mark(_byId(1008), correct: true),
    _mark(_byId(1009), correct: false, reason: MistakeReason.unit),
    _mark(_byId(1010), correct: true),
  ],
  extraWeakTagCounts: {'remainder_calculation': 3, 'round_up_context': 2},
  extraWeakUnitCounts: {'remainder': 4, 'weight': 1},
  extraWeakSectionCounts: {'12': 3, '15': 2, '23': 1},
);

/// 記録が少なく、断定できない架空の児童。
final demoLearnerSparse = DemoLearner(
  id: 'sparse',
  displayName: 'A.K.（架空・記録少）',
  gradeLabel: '小学4年',
  homeLanguage: 'タガログ語',
  profileNote: '診断1問のみ。情報が足りないため、追加確認問題が必要。',
  answerRecords: [
    _mark(_byId(1001), correct: false, reason: MistakeReason.wording),
  ],
  extraWeakTagCounts: {'word_problem': 1},
  extraWeakUnitCounts: {'division': 1},
);

List<DemoLearner> get allDemoLearners => [
  demoLearnerLucas,
  demoLearnerMai,
  demoLearnerSparse,
];
