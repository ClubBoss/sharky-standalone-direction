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

Future<void> _pick(WidgetTester t, {required bool correct}) async {
  final runner = _runner(t).runner;
  await pumpSourceChoreographyToDecisionV1(t, runner.table);
  final option = runner.options.firstWhere((o) => o.isCorrect == correct);
  await _tap(t, 'act0_shell_sizing_preset_${option.id}');
}

Finder _option(String id) => find.byKey(Key('act0_shell_option_$id'));

String _cta(WidgetTester t) {
  final f = find.descendant(
    of: find.byKey(const Key('act0_shell_feedback_continue_cta')),
    matching: find.byType(Text),
  );
  return f.evaluate().isEmpty ? '<none>' : t.widget<Text>(f.first).data!;
}

Future<void> _ready(WidgetTester t) async {
  await pumpSourceChoreographyToDecisionV1(t, _runner(t).runner.table);
  await t.runAsync(
    () async => Future<void>.delayed(const Duration(milliseconds: 400)),
  );
  await t.pumpAndSettle();
}

void main() {
  // Two list formats with long questions: a priced list and a two-answer bluff
  // read. Options are the main action, so all of them must be on screen with
  // the question window, at both enlarged-text sizes, without moving the table.
  for (final id in const [
    'w4_cheap_price_marginal_call',
    'w7_flop_bluff_one_player',
  ]) {
    for (final size in const [Size(393, 852), Size(430, 932)]) {
      testWidgets('long answer list stays on screen with the question: $id '
          'at ${size.width} @1.3', (t) async {
        await _open(t, id, size, textScale: 1.3);
        await _ready(t);
        final runner = _runner(t).runner;
        expect(
          find.byKey(const Key('act0_r55_long_question_shelf')),
          findsOneWidget,
        );
        for (final o in runner.options) {
          final r = t.getRect(_option(o.id));
          expect(r.bottom, lessThanOrEqualTo(size.height), reason: o.id);
          expect(r.height, greaterThanOrEqualTo(44), reason: o.id);
          expect(_option(o.id).hitTestable(), findsOneWidget, reason: o.id);
        }
        // The question is still readable above the options.
        final body = t.getRect(
          find.byKey(const Key('act0_shell_pinned_shelf_body')),
        );
        expect(body.height, greaterThanOrEqualTo(56));
        expect(find.text(runner.question), findsOneWidget);
      });
    }
  }

  testWidgets('at 1.0 the same list needs no shelf and fits', (t) async {
    await _open(t, 'w4_cheap_price_marginal_call', const Size(393, 852));
    await _ready(t);
    for (final o in _runner(t).runner.options) {
      expect(t.getRect(_option(o.id)).bottom, lessThanOrEqualTo(852));
    }
  });

  for (final size in const [Size(393, 852), Size(375, 667)]) {
    testWidgets('answer -> review -> Try same clue with real taps at '
        '${size.width}x${size.height} @1.3', (t) async {
      const id = 'w4_cheap_price_marginal_call';
      await _open(t, id, size, textScale: 1.3);
      await _ready(t);
      final wrong = _runner(t).runner.options.firstWhere((o) => !o.isCorrect);
      // On the compact phone the list may scroll; every option stays reachable.
      await t.ensureVisible(_option(wrong.id));
      await t.pumpAndSettle();
      expect(_option(wrong.id).hitTestable(), findsOneWidget);
      await t.tap(_option(wrong.id));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      final next = find.byKey(const Key('act0_shell_feedback_continue_cta'));
      expect(next, findsOneWidget);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      expect(next.hitTestable(), findsOneWidget);
      expect(t.getRect(next).bottom, lessThanOrEqualTo(size.height));
      expect(t.getRect(next).height, greaterThanOrEqualTo(44));
      expect(_cta(t), 'Try same clue');
      await t.tap(next);
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      // Clean attempt: nothing carried over, every option reachable again.
      expect(_runner(t).selectedTaskId, id);
      expect(_runner(t).runner.selectedOptionId, isNull);
      await _ready(t);
      for (final o in _runner(t).runner.options) {
        await t.ensureVisible(_option(o.id));
        await t.pumpAndSettle();
        expect(_option(o.id).hitTestable(), findsOneWidget, reason: o.id);
      }
    });
  }
}
