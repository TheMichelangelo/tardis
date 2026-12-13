import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stem_laboratory/core/app_assets.dart';
import 'package:stem_laboratory/features/lessons/lesson_page.dart';
import 'package:stem_laboratory/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<StemLesson>> plans(AppLanguage language, int grade) async {
    final raw =
        await rootBundle.loadString(AppAssets.classLessons(grade, language));
    return StemClass.fromJson(jsonDecode(raw))
        .modules
        .singleWhere((module) => module.id == 'module-diagnostic')
        .themes
        .single
        .lessons
        .where((lesson) => lesson.exercises
            .any((exercise) => exercise.text('planAsset').isNotEmpty))
        .toList();
  }

  test('catalogs bundle reading plans but keep PDFs out of the APK', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(
        manifest.listAssets().where((path) => path.endsWith('.tex')), isEmpty);
    for (final language in AppLanguage.values) {
      for (final grade in [5, 6]) {
        final gradePlans = await plans(language, grade);
        expect(gradePlans.length, 3);
        for (final plan in gradePlans) {
          final exercise = plan.visibleExercises.single;
          final attachment = exercise.objectList('attachments').single;
          final path = attachment['path'] as String;
          expect(path, endsWith('.pdf'));
          expect(manifest.listAssets(), isNot(contains(path)));
          final document = jsonDecode(
            await rootBundle.loadString(exercise.text('planAsset')),
          );
          final sections = document['sections'] as List;
          final extended = exercise.text('planAsset').contains('_53_');
          final individual = exercise.text('planAsset').contains('_17_5_');
          final expectedTotal = individual ? 17.5 : (extended ? 53 : 35);
          final expectedLessons = extended ? 53 : 35;
          final semesters =
              sections.where((s) => s['lessons'] != null).toList();
          final schedule =
              semesters.expand((s) => s['lessons'] as List).toList();
          expect(semesters.map((s) => (s['lessons'] as List).length),
              extended ? [24, 29] : [16, 19]);
          expect(schedule.map((e) => e['lesson']),
              List.generate(expectedLessons, (i) => i + 1));
          expect(
              schedule.every((e) => e['hours'] == (individual ? '0,5' : '1')),
              isTrue);
          expect(
              schedule.fold<double>(
                  0,
                  (sum, entry) =>
                      sum + double.parse(entry['hours'].replaceAll(',', '.'))),
              expectedTotal);
          if (individual) {
            final introduction = sections.first['text'] as String;
            expect(introduction, contains('індивідуального навчання'));
            expect(introduction, contains('17,5'));
            expect(
                semesters.map((s) => (s['lessons'] as List).fold<double>(
                    0,
                    (sum, e) =>
                        sum + double.parse(e['hours'].replaceAll(',', '.')))),
                [8, 9.5]);
          }
          expect(schedule.where((e) => e['optional'] == true),
              hasLength(extended ? 18 : 0));
          expect(
              schedule
                  .where((e) => e['optional'] != true)
                  .map((e) => e['baseWeek']),
              List.generate(35, (i) => i + 1));
          if (extended) {
            final options = sections.singleWhere(
                    (s) => s['title'] == 'Опціональні теми за модулями')['text']
                as String;
            expect('Можливі заміни'.allMatches(options).length, 7);
          }
          final moduleHours = <String, double>{};
          for (final entry in schedule) {
            moduleHours.update(entry['module'],
                (v) => v + double.parse(entry['hours'].replaceAll(',', '.')),
                ifAbsent: () =>
                    double.parse(entry['hours'].replaceAll(',', '.')));
          }
          final expected = extended
              ? [4, 11, 8, 8, 7, 7, 8]
              : (grade == 5 ? [3, 7, 5, 5, 5, 5, 5] : [3, 7, 5, 6, 5, 5, 4]);
          expect(moduleHours.values,
              expected.map((hours) => individual ? hours / 2 : hours));
          final rows =
              sections.singleWhere((s) => s['rows'] != null)['rows'] as List;
          expect(
              rows.take(7).map((r) => double.parse(r[3].replaceAll(',', '.'))),
              moduleHours.values);
          if (grade == 6) {
            expect(
                schedule
                    .every((entry) => entry['referenceLabel'] == 'Програма'),
                isTrue);
          }
        }
      }
    }
  });

  testWidgets('plans fit a narrow screen with large text and one PDF button',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final grade in [5, 6]) {
      final loadedPlans =
          await tester.runAsync(() => plans(AppLanguage.ukrainian, grade));
      for (final plan in loadedPlans!) {
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.7)),
            child: child!,
          ),
          home: LessonPage(
            classNumber: grade,
            moduleTitle: 'Діагностувальні роботи',
            lesson: plan,
            isTeacher: false,
          ),
        ));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();
        expect(find.text('Завантажити'), findsOneWidget);
        expect(find.text('Пояснювальна записка'), findsOneWidget);
        expect(find.text('Календарно-тематичний план. ІІ семестр'),
            findsOneWidget);
        expect(
            find.text('STEM-фестиваль. Підсумкова рефлексія'), findsOneWidget);
        final extended =
            plan.exercises.first.text('planAsset').contains('_53_');
        expect(find.textContaining('Урок '), findsNWidgets(extended ? 53 : 35));
        expect(find.textContaining('Тиждень '), findsNothing);
        expect(find.text('Опціональна тема'),
            extended ? findsNWidgets(18) : findsNothing);
        final expectedLessons = extended ? 53 : 35;
        if (plan.exercises.first.text('planAsset').contains('_17_5_')) {
          expect(find.textContaining('• 0,5 год'), findsNWidgets(35));
        }
        expect(find.textContaining('Зошит: с.'), findsNothing);
        expect(find.textContaining('Програма: с.'),
            grade == 6 ? findsNWidgets(expectedLessons) : findsNothing);
        expect(find.textContaining('LaTeX'), findsNothing);
        expect(find.byType(SegmentedButton<ExerciseViewMode>), findsNothing);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
