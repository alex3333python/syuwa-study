import 'app_language.dart';
import 'lesson.dart';
import 'question.dart';

/// JSON codec for Marela lessons and questions.
/// Used by teacher export/import; keeps the existing Dart models as the source of truth.
class MarelaCodec {
  static const formatName = 'marela_lesson_v1';

  static Map<String, dynamic> encodeBundle({
    required Lesson lesson,
    required bool reviewedByTeacher,
  }) {
    return {
      'format': formatName,
      'reviewedByTeacher': reviewedByTeacher,
      'lesson': encodeLesson(lesson),
    };
  }

  static Lesson decodeBundle(Map<String, dynamic> json) {
    final format = json['format']?.toString();
    if (format != null && format != formatName) {
      throw const FormatException('未対応の教材フォーマットです。');
    }
    final lessonRaw = json['lesson'];
    if (lessonRaw is Map<String, dynamic>) {
      return decodeLesson(lessonRaw);
    }
    if (lessonRaw is Map) {
      return decodeLesson(Map<String, dynamic>.from(lessonRaw));
    }
    if (json['id'] != null) {
      return decodeLesson(json);
    }
    throw const FormatException('教材JSONに lesson がありません。');
  }

  static Map<String, dynamic> encodeLesson(Lesson lesson) {
    return {
      'id': lesson.id,
      'levelId': lesson.levelId,
      'type': lesson.type.name,
      'title': lesson.title,
      'description': lesson.description,
      'completed': lesson.completed,
      'locked': lesson.locked,
      'stars': lesson.stars,
      'maxStars': lesson.maxStars,
      'questions': [
        for (final question in lesson.questions) encodeQuestion(question),
      ],
      'steps': [for (final step in lesson.steps) encodeStep(step)],
    };
  }

  static Lesson decodeLesson(Map<String, dynamic> json) {
    return normalizeImportedLesson(
      Lesson(
        id: _int(json['id']) ?? 90000,
        levelId: _int(json['levelId']) ?? 1,
        type: _lessonType(json['type']),
        title: json['title']?.toString() ?? '教師作成教材',
        description: json['description']?.toString() ?? '',
        completed: json['completed'] == true,
        locked: json['locked'] == true,
        stars: _int(json['stars']) ?? 0,
        maxStars: _int(json['maxStars']) ?? 3,
        questions: _list(json['questions']).map(decodeQuestion).toList(),
        steps: _list(json['steps']).map(decodeStep).toList(),
      ),
    );
  }

  /// Fills gaps so Gemini JSON can run in the existing lesson UI.
  static Lesson normalizeImportedLesson(Lesson lesson) {
    final questions = [
      for (var i = 0; i < lesson.questions.length; i++)
        _normalizeQuestion(lesson.questions[i], fallbackId: i + 1),
    ];
    return Lesson(
      id: lesson.id,
      levelId: lesson.levelId,
      type: lesson.type,
      title: lesson.title.trim().isEmpty ? '教師作成教材' : lesson.title,
      description: lesson.description,
      completed: lesson.completed,
      locked: false,
      stars: lesson.stars,
      maxStars: lesson.maxStars == 0 ? 3 : lesson.maxStars,
      questions: questions,
      steps: [
        for (final step in lesson.steps)
          LessonStep(
            id: step.id,
            type: step.type,
            title: step.title,
            explanationSchoolJa: step.explanationSchoolJa,
            explanationEasyJa: step.explanationEasyJa,
            explanationNative: step.explanationNative,
            questions: [
              for (var i = 0; i < step.questions.length; i++)
                _normalizeQuestion(step.questions[i], fallbackId: i + 1),
            ],
          ),
      ],
    );
  }

  static Question normalizeQuestion(Question question, {int fallbackId = 1}) {
    return _normalizeQuestion(question, fallbackId: fallbackId);
  }

  static Question withQuestionId(Question question, int id) {
    final encoded = encodeQuestion(question);
    encoded['id'] = id;
    return decodeQuestion(encoded);
  }

  static Question _normalizeQuestion(
    Question question, {
    required int fallbackId,
  }) {
    var choices = question.choices;
    if (choices.length < 2) {
      choices = [
        ...choices,
        if (choices.isEmpty) '1',
        if (choices.length < 2) '2',
        '3',
        '4',
      ].take(4).toList();
    }
    var correct = question.correctAnswer;
    if (correct < 0 || correct >= choices.length) {
      correct = 0;
    }
    final school = question.promptSchoolJa.trim().isNotEmpty
        ? question.promptSchoolJa
        : (question.question.trim().isNotEmpty
              ? question.question
              : question.promptEasyJa);
    final easy = question.promptEasyJa.trim().isNotEmpty
        ? question.promptEasyJa
        : school;
    return Question(
      id: question.id == 0 ? fallbackId : question.id,
      type: question.type.trim().isEmpty ? 'multiple-choice' : question.type,
      unitId: question.unitId,
      promptSchoolJa: school,
      promptEasyJa: easy,
      promptNative: question.promptNative,
      questionTextRuby: question.questionTextRuby,
      choices: choices,
      choicesRuby: question.choicesRuby,
      correctAnswer: correct,
      correctAnswerText: question.correctAnswerText,
      correctAnswerTextRuby: question.correctAnswerTextRuby,
      explanationEasyJa: question.explanationEasyJa.isNotEmpty
          ? question.explanationEasyJa
          : question.explanation,
      explanation: question.explanation,
      explanationRuby: question.explanationRuby,
      formulaExplanation: question.formulaExplanation,
      formulaExplanationRuby: question.formulaExplanationRuby,
      languagePoint: question.languagePoint,
      languagePointRuby: question.languagePointRuby,
      vocabularyEntries: question.vocabularyEntries,
      explanationNative: question.explanationNative,
      tags: question.tags,
      equationHint: question.equationHint,
      thinkingHint: question.thinkingHint,
      visualHint: question.visualHint,
      visualType: question.visualType,
      visualTitle: question.visualTitle,
      visualDescription: question.visualDescription,
      itemLabel: question.itemLabel,
      itemEmoji: question.itemEmoji,
      itemUnit: question.itemUnit,
      totalCount: question.totalCount,
      groupCount: question.groupCount,
      perGroupCount: question.perGroupCount,
      remainderCount: question.remainderCount,
      pictureDescription: question.pictureDescription,
      diagramType: question.diagramType,
      diagramData: question.diagramData,
      choiceDiagramData: question.choiceDiagramData,
      vocabulary: question.vocabulary,
      grade: question.grade,
      subject: question.subject,
      unit: question.unit,
      question: question.question,
      signDescription: question.signDescription,
    );
  }

  static Map<String, dynamic> encodeStep(LessonStep step) {
    return {
      'id': step.id,
      'type': step.type.name,
      'title': step.title,
      'explanationSchoolJa': step.explanationSchoolJa,
      'explanationEasyJa': step.explanationEasyJa,
      'explanationNative': encodeLanguageMap(step.explanationNative),
      'questions': [
        for (final question in step.questions) encodeQuestion(question),
      ],
    };
  }

  static LessonStep decodeStep(Map<String, dynamic> json) {
    return LessonStep(
      id: json['id']?.toString() ?? 'step',
      type: _stepType(json['type']),
      title: json['title']?.toString() ?? '',
      explanationSchoolJa: json['explanationSchoolJa']?.toString() ?? '',
      explanationEasyJa: json['explanationEasyJa']?.toString() ?? '',
      explanationNative: decodeLanguageMap(json['explanationNative']),
      questions: _list(json['questions']).map(decodeQuestion).toList(),
    );
  }

  static Map<String, dynamic> encodeQuestion(Question question) {
    return {
      'id': question.id,
      'type': question.type,
      'unitId': question.unitId,
      'promptSchoolJa': question.promptSchoolJa,
      'promptEasyJa': question.promptEasyJa,
      'promptNative': encodeLanguageMap(question.promptNative),
      'questionTextRuby': question.questionTextRuby,
      'choices': question.choices,
      'choicesRuby': question.choicesRuby,
      'correctAnswer': question.correctAnswer,
      'correctAnswerText': question.correctAnswerText,
      'correctAnswerTextRuby': question.correctAnswerTextRuby,
      'explanationEasyJa': question.explanationEasyJa,
      'explanation': question.explanation,
      'explanationRuby': question.explanationRuby,
      'formulaExplanation': question.formulaExplanation,
      'formulaExplanationRuby': question.formulaExplanationRuby,
      'languagePoint': question.languagePoint,
      'languagePointRuby': question.languagePointRuby,
      'vocabularyEntries': [
        for (final entry in question.vocabularyEntries) encodeVocabulary(entry),
      ],
      'explanationNative': encodeLanguageMap(question.explanationNative),
      'tags': question.tags,
      'equationHint': question.equationHint,
      'thinkingHint': question.thinkingHint,
      'visualHint': question.visualHint,
      'visualType': question.visualType.name,
      'visualTitle': question.visualTitle,
      'visualDescription': question.visualDescription,
      'itemLabel': question.itemLabel,
      'itemEmoji': question.itemEmoji,
      'itemUnit': question.itemUnit,
      'totalCount': question.totalCount,
      'groupCount': question.groupCount,
      'perGroupCount': question.perGroupCount,
      'remainderCount': question.remainderCount,
      'pictureDescription': question.pictureDescription,
      'diagramType': question.diagramType,
      'diagramData': question.diagramData,
      'choiceDiagramData': question.choiceDiagramData,
      'vocabulary': question.vocabulary,
      'grade': question.grade,
      'subject': question.subject,
      'unit': question.unit,
      'question': question.question,
      'signDescription': question.signDescription,
    };
  }

  static Question decodeQuestion(Map<String, dynamic> json) {
    return Question(
      id: _int(json['id']) ?? 0,
      type: json['type']?.toString() ?? 'multiple-choice',
      unitId: json['unitId']?.toString() ?? '',
      promptSchoolJa: json['promptSchoolJa']?.toString() ?? '',
      promptEasyJa: json['promptEasyJa']?.toString() ?? '',
      promptNative: decodeLanguageMap(json['promptNative']),
      questionTextRuby: json['questionTextRuby']?.toString() ?? '',
      choices: _stringList(json['choices'] ?? json['options']),
      choicesRuby: _stringList(json['choicesRuby']),
      correctAnswer: _int(json['correctAnswer']) ?? 0,
      correctAnswerText: json['correctAnswerText']?.toString() ?? '',
      correctAnswerTextRuby: json['correctAnswerTextRuby']?.toString() ?? '',
      explanationEasyJa: json['explanationEasyJa']?.toString() ?? '',
      explanation: json['explanation']?.toString() ?? '',
      explanationRuby: json['explanationRuby']?.toString() ?? '',
      formulaExplanation: json['formulaExplanation']?.toString() ?? '',
      formulaExplanationRuby: json['formulaExplanationRuby']?.toString() ?? '',
      languagePoint: json['languagePoint']?.toString() ?? '',
      languagePointRuby: json['languagePointRuby']?.toString() ?? '',
      vocabularyEntries: _list(
        json['vocabularyEntries'],
      ).map(decodeVocabulary).toList(),
      explanationNative: decodeLanguageMap(json['explanationNative']),
      tags: _stringList(json['tags']),
      equationHint: json['equationHint']?.toString() ?? '',
      thinkingHint: json['thinkingHint']?.toString() ?? '',
      visualHint: json['visualHint']?.toString() ?? '',
      visualType: _visualType(json['visualType']),
      visualTitle: json['visualTitle']?.toString() ?? '',
      visualDescription: json['visualDescription']?.toString() ?? '',
      itemLabel: json['itemLabel']?.toString() ?? '',
      itemEmoji: json['itemEmoji']?.toString() ?? '●',
      itemUnit: json['itemUnit']?.toString() ?? 'こ',
      totalCount: _int(json['totalCount']),
      groupCount: _int(json['groupCount']),
      perGroupCount: _int(json['perGroupCount']),
      remainderCount: _int(json['remainderCount']),
      pictureDescription: json['pictureDescription']?.toString() ?? '',
      diagramType: json['diagramType']?.toString() ?? '',
      diagramData: _stringMap(json['diagramData']),
      choiceDiagramData: _mapList(json['choiceDiagramData']),
      vocabulary: _stringList(json['vocabulary']),
      grade: _int(json['grade']),
      subject: json['subject']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
      question: json['question']?.toString() ?? '',
      signDescription: json['signDescription']?.toString() ?? '',
    );
  }

  static Map<String, dynamic> encodeVocabulary(VocabularyEntry entry) {
    return {
      'term': entry.term,
      'surfaces': entry.surfaces,
      'reading': entry.reading,
      'simpleJapanese': entry.simpleJapanese,
      'translations': encodeLanguageMap(entry.translations),
      'exampleSentence': entry.exampleSentence,
      'category': entry.category,
    };
  }

  static VocabularyEntry decodeVocabulary(Map<String, dynamic> json) {
    return VocabularyEntry(
      term: json['term']?.toString() ?? '',
      surfaces: _stringList(json['surfaces']),
      reading: json['reading']?.toString() ?? '',
      simpleJapanese: json['simpleJapanese']?.toString() ?? '',
      translations: decodeLanguageMap(json['translations']),
      exampleSentence: json['exampleSentence']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
    );
  }

  static Map<String, String> encodeLanguageMap(
    Map<AppLanguage, String> values,
  ) {
    return {
      for (final entry in values.entries)
        if (entry.value.trim().isNotEmpty) entry.key.name: entry.value,
    };
  }

  static Map<AppLanguage, String> decodeLanguageMap(dynamic raw) {
    if (raw is! Map) return const {};
    final decoded = <AppLanguage, String>{};
    for (final entry in raw.entries) {
      final value = entry.value?.toString().trim() ?? '';
      if (value.isEmpty) continue;
      decoded[AppLanguageLabel.fromStorageValue(entry.key.toString())] = value;
    }
    return decoded;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return [for (final item in raw) item.toString()];
  }

  static Map<String, String> _stringMap(dynamic raw) {
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        entry.key.toString(): entry.value.toString(),
    };
  }

  static List<Map<String, String>> _mapList(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map)
          {
            for (final entry in item.entries)
              entry.key.toString(): entry.value.toString(),
          },
    ];
  }

  static List<Map<String, dynamic>> _list(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, dynamic>)
          item
        else if (item is Map)
          Map<String, dynamic>.from(item),
    ];
  }

  static LessonType _lessonType(dynamic raw) {
    return raw?.toString() == 'diagnosis'
        ? LessonType.diagnosis
        : LessonType.practice;
  }

  static LessonStepType _stepType(dynamic raw) {
    switch (raw?.toString()) {
      case 'guidedPractice':
        return LessonStepType.guidedPractice;
      case 'independentPractice':
        return LessonStepType.independentPractice;
      case 'summary':
        return LessonStepType.summary;
      default:
        return LessonStepType.learn;
    }
  }

  static QuestionVisualType _visualType(dynamic raw) {
    return QuestionVisualType.values.firstWhere(
      (type) => type.name == raw?.toString(),
      orElse: () => QuestionVisualType.none,
    );
  }
}
