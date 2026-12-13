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
        expect(gradePlans.length, 2);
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
          final extended = exercise.text('planAsset').contains('52_5');
          final semesters = sections.where((s) => s['weeks'] != null).toList();
          final schedule = semesters.expand((s) => s['weeks'] as List).toList();
          expect(semesters.map((s) => (s['weeks'] as List).length), [16, 19]);
          expect(
              schedule.map((e) => e['week']), List.generate(35, (i) => i + 1));
          final total = schedule.fold<double>(0,
              (sum, e) => sum + double.parse(e['hours'].replaceAll(',', '.')));
          expect(total, extended ? 52.5 : 35);
          if (extended) {
            final extras = schedule.map((e) => e['additional'] as Map).toList();
            expect(extras, hasLength(35));
            expect(extras.map((e) => e['topic']).toSet(), hasLength(35));
            expect(extras.map((e) => e['activity']).toSet(), hasLength(35));
            var additionalHours = 0.0;
            for (var i = 0; i < schedule.length; i++) {
              final main = schedule[i];
              final extra = extras[i];
              expect(main['baseHours'], '1');
              expect(extra['hours'], '0,5');
              expect(extra['module'], main['module']);
              expect(extra['topic'], isNot(main['topic']));
              expect(extra['activity'], isNotEmpty);
              expect(extra['outcome'], isNotEmpty);
              expect(extra['activity'],
                  isNot(contains('Поглибити дослідження за темою')));
              additionalHours +=
                  double.parse(extra['hours'].replaceAll(',', '.'));
            }
            expect(additionalHours, 17.5);
          } else {
            expect(schedule.every((e) => e['additional'] == null), isTrue);
          }
          final moduleHours = <String, double>{};
          for (final entry in schedule) {
            moduleHours.update(entry['module'],
                (v) => v + double.parse(entry['hours'].replaceAll(',', '.')),
                ifAbsent: () =>
                    double.parse(entry['hours'].replaceAll(',', '.')));
          }
          final expected =
              grade == 5 ? [3, 7, 5, 5, 5, 5, 5] : [3, 7, 5, 6, 5, 5, 4];
          expect(moduleHours.values,
              expected.map((v) => v * (extended ? 1.5 : 1)));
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
        const expectedLessons = 35;
        expect(find.textContaining('Тиждень '), findsNWidgets(expectedLessons));
        expect(find.textContaining('Додаткова тема • 0,5 год'),
            plan.id.contains('48-hours') ? findsNWidgets(35) : findsNothing);
        expect(find.textContaining('Урок '), findsNothing);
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
