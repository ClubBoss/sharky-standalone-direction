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

void main() {
  for (final c in const [
    (Size(430, 932), 1.0, false),
    (Size(393, 852), 1.0, false),
    (Size(375, 667), 1.0, true),
    (Size(393, 852), 1.3, true),
  ]) {
    testWidgets(
      'choosing a size brings Lock into view at ${c.$1.width}x${c.$1.height} '
      '@${c.$2}',
      (t) async {
        final id = _taskIdEndingWith('dry_size');
        await _open(t, id, c.$1, textScale: c.$2);
        final runner = _runner(t).runner;
        await pumpSourceChoreographyToDecisionV1(t, runner.table);
        final cta = find.byKey(const Key('act0_shell_sizing_confirm_cta'));
        final scroll = find.byKey(const Key('act0_shell_lower_stage_scroll'));
        final option = runner.options.firstWhere((o) => !o.isCorrect);
        final chip = find.byKey(Key('act0_shell_sizing_preset_${option.id}'));
        final needsScroll = t.getRect(cta).bottom > c.$1.height;
        expect(needsScroll, c.$3, reason: 'frame must exercise the scenario');
        await t.tap(chip);
        await t.pumpAndSettle();
        final rect = t.getRect(cta);
        expect(rect.bottom, lessThanOrEqualTo(c.$1.height));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.height, greaterThanOrEqualTo(40));
        expect(_confirmEnabled(t), isTrue);
        expect(_confirmLabel(t), startsWith('Lock'));
        // The chosen size lane stays on screen with the button.
        expect(t.getRect(chip).top, greaterThanOrEqualTo(0));
        expect(t.getRect(chip).bottom, lessThanOrEqualTo(c.$1.height));
        if (!c.$3 && scroll.evaluate().isNotEmpty) {
          final state = t.state<ScrollableState>(
            find.descendant(of: scroll, matching: find.byType(Scrollable)),
          );
          expect(state.position.pixels, 0, reason: 'already visible: no jump');
        }
      },
    );
  }
}
