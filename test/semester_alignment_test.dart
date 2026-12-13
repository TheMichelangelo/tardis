import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stem_laboratory/core/app_assets.dart';
import 'package:stem_laboratory/core/lesson_code.dart';
import 'package:stem_laboratory/models.dart';
import 'package:stem_laboratory/repository.dart';

Iterable<StemLesson> lessons(StemClass data) =>
    data.modules.expand((m) => m.themes).expand((t) => t.lessons);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final grade in [5, 6]) {
    for (final language in AppLanguage.values) {
      test('grade $grade ${language.code}: semester 1 follows both plans 1:1',
          () async {
        final data = await LessonRepository().load(grade, language: language);
        final semester = lessons(data).where((l) => l.semester == 1).toList();
        expect(semester, hasLength(16));
        expect(
            semester.map((l) => l.planWeek), List.generate(16, (i) => i + 1));
        for (final suffix in ['35', '53']) {
          final raw = await rootBundle.loadString(
              'src/data/${grade}_diagnostic/stem_${grade}_plan_${suffix}_hours.json');
          final plan = jsonDecode(raw) as Map<String, dynamic>;
          final weeks = (plan['sections'] as List)
              .where((s) => s['lessons'] != null)
              .expand((s) => s['lessons'] as List)
              .where((e) => e['optional'] != true && e['baseWeek'] <= 16)
              .toList();
          expect(weeks, hasLength(16));
          for (var i = 0; i < 16; i++) {
            final lesson = semester[i];
            expect(lesson.planWeek, weeks[i]['baseWeek']);
            if (language == AppLanguage.ukrainian) {
              expect(lesson.title, 'Урок ${i + 1}. ${weeks[i]['topic']}');
            }
            if (lesson.id == 'automatic-watering') {
              expect(lesson.visibleExercises, hasLength(4));
              expect(LessonCode.availableMask(lesson), 15);
            } else {
              expect(lesson.visibleExercises.length, greaterThanOrEqualTo(5));
            }
            final shared = await LessonRepository().loadShared(
                LessonCode(
                    classNumber: grade,
                    lessonNumber: lesson.number!,
                    exerciseMask: LessonCode.availableMask(lesson)),
                language: language);
            expect(shared.lesson.id, lesson.id);
            expect(shared.lesson.planWeek, i + 1);
            expect(shared.lesson.semester, 1);
            expect(StemLesson.fromJson(lesson.toJson()).planWeek, i + 1);
          }
        }
      });
    }
  }

  test('merged lessons retain their original sharing numbers and slots',
      () async {
    final expected = {
      5: {
        7: 'lesson-7-doslidzhennya-umov-ta-zasobiv-navchannya',
        21: 'lesson-21-ukrayina-kosmichna'
      },
      6: {10: 'simple-machines7', 19: 'windowsill-garden-presentation'},
    };
    for (final grade in expected.keys) {
      final data = await LessonRepository().load(grade);
      final additional =
          data.modules.singleWhere((m) => m.id == 'module-diagnostic');
      for (final entry in expected[grade]!.entries) {
        final lesson = additional.themes
            .expand((t) => t.lessons)
            .singleWhere((l) => l.id == entry.value);
        expect(lesson.semester, isNull);
        expect(lesson.number, entry.key);
        final shared = await LessonRepository().loadShared(LessonCode(
            classNumber: grade,
            lessonNumber: entry.key,
            exerciseMask: LessonCode.availableMask(lesson)));
        expect(shared.lesson.exercises.map((e) => e.id),
            lesson.exercises.map((e) => e.id));
      }
    }
  });

  test(
      'grade 5 teaches forces before the Universe and preserves code identities',
      () async {
    for (final language in AppLanguage.values) {
      final data = await LessonRepository().load(5, language: language);
      final ids = data.modules.map((m) => m.id).toList();
      expect(ids.indexOf('module-t3'), lessThan(ids.indexOf('module-t2')));
      final force = data.modules.singleWhere((m) => m.id == 'module-t3');
      final nature = data.modules.singleWhere((m) => m.id == 'module-t2');
      expect(force.themes.expand((t) => t.lessons).map((l) => l.planWeek),
          [11, 12, 13, 14, 15]);
      expect(nature.themes.expand((t) => t.lessons).map((l) => l.planWeek),
          [16, 17, 18, 19, 20]);
      expect(
          nature.themes.expand((t) => t.lessons).where((l) => l.semester == 1),
          hasLength(1));
      final friction = await LessonRepository()
          .loadShared(LessonCode.tryParse('5120001')!, language: language);
      expect(friction.lesson.id,
          'lesson-12-syla-tertya-shcho-stanetsya-yakshcho-von');
      expect(friction.lesson.planWeek, 12);
      final summary = await LessonRepository()
          .loadShared(LessonCode.tryParse('5160001')!, language: language);
      expect(summary.module.id, 'module-diagnostic');
    }
  });

  test('new lessons contain ten usable slots and worked solutions', () async {
    for (final grade in [5, 6]) {
      final data = await LessonRepository().load(grade);
      final ids = grade == 5
          ? ['stem-5-school-model-testing', 'stem-5-night-sky-optics']
          : [
              'stem-6-resume-development-plan',
              'stem-6-plant-care-florarium',
              'stem-6-wheel-radius-circumference'
            ];
      for (final id in ids) {
        final lesson = lessons(data).singleWhere((l) => l.id == id);
        expect(lesson.visibleExercises, hasLength(10));
        expect(lesson.exercises.map((e) => e.id).toSet(), hasLength(10));
        for (final exercise in lesson.exercises) {
          expect(exercise.text('text'), isNotEmpty);
          expect(exercise.solution, isNotEmpty);
        }
        expect(lesson.exercises.last.type, ExerciseType.homework);
      }
    }
  });

  test('changed modules match the 3 + 7 + 5 + 1 semester distribution',
      () async {
    for (final grade in [5, 6]) {
      final data = await LessonRepository().load(grade);
      expect(
          data.modules
              .map((m) => m.themes
                  .expand((t) => t.lessons)
                  .where((l) => l.semester == 1)
                  .length)
              .where((n) => n > 0),
          [3, 7, 5, 1]);
    }
  });
}
