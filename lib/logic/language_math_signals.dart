import '../models/answer_record.dart';

/// Splits existing weak-signal tags and mistake reasons into math vs Japanese.
/// This is a local heuristic for teacher reports; Gemini analysis goes further.
class LanguageMathSnapshot {
  final int mathStruggleCount;
  final int languageStruggleCount;
  final List<String> mathUnits;
  final List<String> languageExpressions;
  final List<String> evidence;
  final bool insufficientData;

  const LanguageMathSnapshot({
    required this.mathStruggleCount,
    required this.languageStruggleCount,
    required this.mathUnits,
    required this.languageExpressions,
    required this.evidence,
    required this.insufficientData,
  });

  bool get languageLikelyPrimary {
    if (insufficientData) return false;
    return languageStruggleCount > mathStruggleCount;
  }

  bool get mathLikelyPrimary {
    if (insufficientData) return false;
    return mathStruggleCount > languageStruggleCount;
  }
}

class LanguageMathSignals {
  static const languageTags = {
    'word_problem',
    'asked_meaning',
    'school_japanese_equally',
    'school_japanese_each',
    'school_japanese_more_than',
    'unit',
    'kilometer',
    'kilogram',
    'gram',
  };

  static const mathTags = {
    'division',
    'equal-sharing',
    'equal_share',
    'measurement-division',
    'remainder',
    'remainder_calculation',
    'remainder_check',
    'elapsed_time',
    'minutes_after',
    'multiplication_connection',
    'no_remainder',
    'zero_division',
  };

  static LanguageMathSnapshot fromCounts({
    required Map<String, int> weakTagCounts,
    required Map<String, int> weakUnitCounts,
    Map<String, int> mistakeReasonCounts = const {},
  }) {
    var math = 0;
    var language = 0;
    final evidence = <String>[];
    final expressions = <String>[];

    void addLanguage(String label, int count) {
      if (count <= 0) return;
      language += count;
      expressions.add(label);
      evidence.add('$label ×$count');
    }

    void addMath(String label, int count) {
      if (count <= 0) return;
      math += count;
      evidence.add('$label ×$count');
    }

    for (final entry in weakTagCounts.entries) {
      final tag = entry.key;
      if (tag.startsWith('school_japanese_') || languageTags.contains(tag)) {
        addLanguage(_tagLabel(tag), entry.value);
      } else if (mathTags.contains(tag)) {
        addMath(_tagLabel(tag), entry.value);
      }
    }

    final wording = mistakeReasonCounts[MistakeReason.wording.storageValue] ??
        mistakeReasonCounts['wording'] ??
        0;
    final asked = mistakeReasonCounts[MistakeReason.askedMeaning.storageValue] ??
        mistakeReasonCounts['askedMeaning'] ??
        0;
    final unit = mistakeReasonCounts[MistakeReason.unit.storageValue] ??
        mistakeReasonCounts['unit'] ??
        0;
    final calc = mistakeReasonCounts[MistakeReason.calculation.storageValue] ??
        mistakeReasonCounts['calculation'] ??
        0;

    addLanguage('問題文の言葉', wording);
    addLanguage('問いの意味', asked);
    addLanguage('単位のことば', unit);
    addMath('計算', calc);

    final totalEvents = math + language + weakUnitCounts.values.fold(0, (a, b) => a + b);
    return LanguageMathSnapshot(
      mathStruggleCount: math,
      languageStruggleCount: language,
      mathUnits: weakUnitCounts.keys.toList(),
      languageExpressions: expressions.toSet().toList(),
      evidence: evidence.take(8).toList(),
      insufficientData: totalEvents < 3,
    );
  }

  static String _tagLabel(String tag) {
    switch (tag) {
      case 'school_japanese_equally':
        return '「等しく」';
      case 'school_japanese_each':
        return '「ずつ」';
      case 'school_japanese_more_than':
        return '「より〜」';
      case 'word_problem':
        return '文章題';
      case 'asked_meaning':
        return '何を聞かれているか';
      case 'equal-sharing':
      case 'equal_share':
        return '等分除';
      case 'measurement-division':
        return '包含除';
      case 'remainder_calculation':
        return 'あまりの計算';
      default:
        return tag;
    }
  }
}
