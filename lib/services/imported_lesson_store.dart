import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/lesson.dart';
import '../models/marela_codec.dart';

class ImportedLessonStore {
  static const storageKey = 'imported_marela_lessons_v1';
  static const idCursorKey = 'imported_marela_lesson_id_cursor';

  Future<List<Lesson>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(storageKey) ?? const [];
    final lessons = <Lesson>[];
    for (final item in raw) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          lessons.add(MarelaCodec.decodeLesson(decoded));
        } else if (decoded is Map) {
          lessons.add(
            MarelaCodec.decodeLesson(Map<String, dynamic>.from(decoded)),
          );
        }
      } catch (_) {
        continue;
      }
    }
    return lessons;
  }

  Future<void> save(List<Lesson> lessons) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, [
      for (final lesson in lessons)
        jsonEncode(MarelaCodec.encodeLesson(lesson)),
    ]);
  }

  Future<Lesson> addReviewed(Lesson lesson) async {
    final existing = await load();
    final nextId = await _nextId();
    final normalized = MarelaCodec.normalizeImportedLesson(lesson);
    final stored = Lesson(
      id: nextId,
      levelId: normalized.levelId,
      type: LessonType.practice,
      title: normalized.title,
      description: normalized.description,
      completed: false,
      locked: false,
      stars: 0,
      maxStars: normalized.maxStars == 0 ? 3 : normalized.maxStars,
      questions: [
        for (var i = 0; i < normalized.questions.length; i++)
          MarelaCodec.withQuestionId(
            normalized.questions[i],
            nextId * 100 + i + 1,
          ),
      ],
      steps: normalized.steps,
    );
    existing.add(stored);
    await save(existing);
    return stored;
  }

  Future<void> updateProgress(Lesson lesson) async {
    final existing = await load();
    final index = existing.indexWhere((item) => item.id == lesson.id);
    if (index == -1) return;
    existing[index] = lesson;
    await save(existing);
  }

  Future<int> _nextId() async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(idCursorKey) ?? 90000;
    final next = current + 1;
    await prefs.setInt(idCursorKey, next);
    return next;
  }
}
