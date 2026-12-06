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

const _questions = {
  'dry_size': 'Which size fits the small-bet plan when weaker queens can call?',
  'value_size': 'How much can you bet to get the most chips from those calls?',
};

String _taskIdEndingWith(String suffix) => _worlds
    .expand((world) => world.lessons)
    .expand((lesson) => lesson.courseTaskList)
    .singleWhere(
      (task) =>
          task.taskId.endsWith(suffix) &&
          task.runner.question == _questions[suffix],
    )
    .taskId;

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

String? _confirmLabel(WidgetTester t) {
  final finder = find.descendant(
    of: find.byKey(const Key('act0_shell_sizing_confirm_cta')),
    matching: find.byType(Text),
  );
  return finder.evaluate().isEmpty ? null : t.widget<Text>(finder.first).data;
}

bool _confirmEnabled(WidgetTester t) {
  final button = t.widget<FilledButton>(
    find.byKey(const Key('act0_shell_sizing_confirm_cta')),
  );
  return button.onPressed != null;
}

Rect _rect(WidgetTester t, String key) => t.getRect(find.byKey(Key(key)));

void main() {
  // Choosing a size must never need a scroll under the table: the sizing lane,
  // the chosen amount and Lock are visible together, and choosing does not
  // move the explanation or the table.
  for (final suffix in const ['dry_size', 'value_size']) {
    for (final c in const [
      (Size(375, 667), 1.3),
      (Size(393, 852), 1.3),
      (Size(393, 852), 1.0),
      (Size(430, 932), 1.0),
    ]) {
      testWidgets('sizing lane and Lock stay visible together: $suffix at '
          '${c.$1.width}x${c.$1.height} @${c.$2}', (t) async {
        final id = _taskIdEndingWith(suffix);
        await _open(t, id, c.$1, textScale: c.$2);
        final runner = _runner(t).runner;
        await pumpSourceChoreographyToDecisionV1(t, runner.table);
        await t.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 400)),
        );
        await t.pumpAndSettle();
        final h = c.$1.height;
        final cta = find.byKey(const Key('act0_shell_sizing_confirm_cta'));
        final chips = [
          for (final o in runner.options)
            find.byKey(Key('act0_shell_sizing_preset_${o.id}')),
        ];
        // Before choosing: every size and the action are on screen.
        for (final chip in chips) {
          expect(chip, findsOneWidget);
          expect(t.getRect(chip).bottom, lessThanOrEqualTo(h));
          expect(t.getRect(chip).height, greaterThanOrEqualTo(44));
        }
        expect(t.getRect(cta).bottom, lessThanOrEqualTo(h));
        expect(_confirmEnabled(t), isFalse);
        final hero = find.byKey(const Key('act0_shell_seat_node_btn'));
        final heroBefore = hero.evaluate().isEmpty ? null : t.getRect(hero);

        final wrong = runner.options.firstWhere((o) => !o.isCorrect);
        final chip = find.byKey(Key('act0_shell_sizing_preset_${wrong.id}'));
        final ctaBefore = t.getRect(cta);
        await t.tap(chip);
        await t.pumpAndSettle();
        // After choosing: nothing moved, Lock names the chosen size.
        expect(t.getRect(cta), ctaBefore, reason: 'no jump after choosing');
        expect(t.getRect(cta).bottom, lessThanOrEqualTo(h));
        expect(t.getRect(cta).height, greaterThanOrEqualTo(44));
        expect(_confirmEnabled(t), isTrue);
        expect(_confirmLabel(t), startsWith('Lock'));
        expect(t.getRect(chip).bottom, lessThanOrEqualTo(h));
        if (heroBefore != null) expect(t.getRect(hero), heroBefore);
        // No size stays hidden behind the table.
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('How we got here is folded on compact and opens on tap', (
    t,
  ) async {
    final id = _taskIdEndingWith('dry_size');
    await _open(t, id, const Size(375, 667), textScale: 1.3);
    await pumpSourceChoreographyToDecisionV1(t, _runner(t).runner.table);
    await t.pumpAndSettle();
    final toggle = find.byKey(const Key('act0_shell_street_replay_toggle'));
    expect(toggle, findsOneWidget);
    expect(
      find.byKey(const Key('act0_shell_street_replay_inline')),
      findsNothing,
    );
    await t.ensureVisible(toggle);
    await t.pumpAndSettle();
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(
      find.byKey(const Key('act0_shell_street_replay_inline')),
      findsOneWidget,
    );
    // Lock is still on screen while the history is open.
    expect(
      _rect(t, 'act0_shell_sizing_confirm_cta').bottom,
      lessThanOrEqualTo(667),
    );
  });

  for (final suffix in const ['dry_size', 'value_size']) {
    testWidgets('after Lock at 375x667 @1.3 the feedback action is '
        'reachable: $suffix', (t) async {
      final id = _taskIdEndingWith(suffix);
      await _open(t, id, const Size(375, 667), textScale: 1.3);
      final runner = _runner(t).runner;
      await pumpSourceChoreographyToDecisionV1(t, runner.table);
      await t.pumpAndSettle();
      final wrong = runner.options.firstWhere((o) => !o.isCorrect);
      await t.tap(find.byKey(Key('act0_shell_sizing_preset_${wrong.id}')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('act0_shell_sizing_confirm_cta')));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      final next = find.byKey(const Key('act0_shell_feedback_continue_cta'));
      expect(next, findsOneWidget);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      expect(next.hitTestable(), findsOneWidget);
      expect(t.getRect(next).bottom, lessThanOrEqualTo(667));
      expect(t.getRect(next).height, greaterThanOrEqualTo(44));
    });
  }
}
