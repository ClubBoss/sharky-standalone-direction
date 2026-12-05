import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/act0_source_choreography_test_wait_v1.dart';
import '../support/act0_widget_test_theme_v1.dart';

final _worlds = Act0ShellStateV1.sample.worlds;

Act0LessonCardV1 _lesson(String id) => _worlds
    .expand((world) => world.lessons)
    .singleWhere(
      (lesson) => lesson.courseTaskList.any((task) => task.taskId == id),
    );

Act0LessonRunnerShellV1 _runner(WidgetTester t) =>
    t.widget(find.byType(Act0LessonRunnerShellV1));

Future<void> _tap(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  expect(finder, findsOneWidget, reason: key);
  await Scrollable.ensureVisible(t.element(finder), alignment: .5);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

Future<void> _open(
  WidgetTester t,
  String source,
  Size size, {
  double textScale = 1,
}) async {
  final lesson = _lesson(source);
  final world = _worlds.singleWhere((w) => w.lessons.contains(lesson));
  final previous = [
    for (final w in _worlds.takeWhile((w) => w != world)) ...w.lessons,
    ...world.lessons.takeWhile((l) => l != lesson),
  ];
  final completed = [
    for (final l in previous) ...l.courseTaskList,
    ...lesson.courseTaskList.takeWhile((task) => task.taskId != source),
  ];
  SharedPreferences.setMockInitialValues({
    'act0_welcome_completed_v1': true,
    'intake_completed_v1': true,
    'act0_shell_progress_v1': jsonEncode({
      'schemaVersion': 20,
      'pendingDecisionAssistance': <Object>[],
      'learningEvidenceHistory': <Object>[],
      'learningEvidenceLineage': const Act0LearningEvidenceHistoryV1()
          .lineagePayload(),
      'durableRetentionHistory': <Object>[],
      'completedTaskIds': completed.map((task) => task.taskId).toList(),
      'completedLessonIds': previous.map((l) => l.lessonId).toList(),
      'skippedTaskIds': <String>[],
      'earnedXp': completed.fold(0, (sum, task) => sum + task.rewardXp),
      'selectedWorldId': world.worldId,
      'selectedLessonId': lesson.lessonId,
      'selectedTaskId': source,
    }),
  });
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: act0WidgetTestThemeV1,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const Act0ShellPreviewScreenV1(showPlacementOnStart: false),
    ),
  );
  await t.pumpAndSettle();
  await t.runAsync(
    () async => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await t.pumpAndSettle();
  await t.tap(find.text('Learn').last);
  await t.pumpAndSettle();
  await _tap(t, 'act0_shell_current_mission_cta');
  expect(_runner(t).selectedTaskId, source);
}

ScrollPosition _supportPosition(WidgetTester t) => t
    .state<ScrollableState>(
      find.descendant(
        of: find.byKey(
          const Key('act0_learning_scene_v3_theory_support_scroll'),
        ),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  for (final c in const [
    (Size(393, 852), 1.0),
    (Size(393, 852), 1.3),
    (Size(375, 667), 1.3),
  ]) {
    testWidgets(
      'long authored intro: overflow reachable, redraw keeps position, next '
      'page starts at top at ${c.$1.width}x${c.$1.height} @${c.$2}',
      (t) async {
        await _open(t, 'hand_discipline_buckets_intro', c.$1, textScale: c.$2);
        final cta = find.byKey(const Key('act0_shell_continue_cta'));
        expect(cta, findsOneWidget);
        expect(t.getRect(cta).bottom, lessThanOrEqualTo(c.$1.height));
        var pages = 0;
        var overflowed = 0;
        while (true) {
          pages++;
          final pos = _supportPosition(t);
          if (pos.maxScrollExtent > 1) {
            overflowed++;
            pos.jumpTo(pos.maxScrollExtent);
            await t.pump();
            final before = _supportPosition(t).pixels;
            expect(before, greaterThan(0));
            // Ordinary redraw of the same page.
            await t.pump(const Duration(milliseconds: 400));
            await t.pumpAndSettle();
            expect(_supportPosition(t).pixels, before);
          }
          final next = find.byKey(const Key('act0_shell_continue_cta'));
          final label = t
              .widget<Text>(
                find.descendant(of: next, matching: find.byType(Text)).first,
              )
              .data;
          if (label != 'Next') break;
          final beforeStep = _runner(t).runner.teachingStepIndex;
          // Teaching pages gate Next behind reading time; wait it out.
          await t.pump(const Duration(seconds: 6));
          await t.pumpAndSettle();
          await t.tap(next);
          await t.pumpAndSettle();
          expect(
            _runner(t).runner.teachingStepIndex != beforeStep ||
                _runner(t).runner.phase != Act0LessonPhaseV1.theory,
            isTrue,
            reason: 'Next must change the page',
          );
          if (_runner(t).runner.phase != Act0LessonPhaseV1.theory) break;
          // New page opens at the top.
          expect(_supportPosition(t).pixels, 0);
          if (pages > 6) break;
        }
        expect(overflowed, greaterThan(0), reason: 'frame must reach overflow');
        expect(pages, greaterThan(1), reason: 'page change must be reached');
      },
    );
  }
}
