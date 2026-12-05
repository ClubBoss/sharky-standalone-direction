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
  for (final size in const [Size(393, 852), Size(430, 932)]) {
    for (final suffix in const ['dry_size', 'value_size']) {
      testWidgets(
        'Try same clue starts with no size chosen: $suffix at ${size.width}',
        (t) async {
          final id = _taskIdEndingWith(suffix);
          await _open(t, id, size);
          await _pick(t, correct: false);
          expect(_confirmEnabled(t), isTrue);
          await _tap(t, 'act0_shell_sizing_confirm_cta');
          await _tap(t, 'act0_shell_feedback_continue_cta');
          expect(_runner(t).selectedTaskId, id);
          // Clean attempt: nothing is highlighted and Lock cannot send the
          // previous wrong size.
          expect(_confirmLabel(t), 'Select one size');
          expect(_confirmEnabled(t), isFalse);
          // Choosing again works and can be a different (correct) size.
          await _pick(t, correct: true);
          expect(_confirmEnabled(t), isTrue);
          await _tap(t, 'act0_shell_sizing_confirm_cta');
          expect(find.textContaining('Fixed'), findsWidgets);
        },
      );
    }
  }

  testWidgets(
    'second miss then Review opens that exact task with no size pre-chosen',
    (t) async {
      final id = _taskIdEndingWith('dry_size');
      await _open(t, id, const Size(393, 852));
      await _pick(t, correct: false);
      await _tap(t, 'act0_shell_sizing_confirm_cta');
      await _tap(t, 'act0_shell_feedback_continue_cta');
      await _pick(t, correct: false);
      await _tap(t, 'act0_shell_sizing_confirm_cta');
      // Second miss: the CTA continues the lesson, it does not retry again.
      final cta = find.descendant(
        of: find.byKey(const Key('act0_shell_feedback_continue_cta')),
        matching: find.byType(Text),
      );
      expect(t.widget<Text>(cta.first).data, isNot('Try same clue'));
      await t.tap(find.byKey(const Key('act0_shell_runner_back')));
      await t.pumpAndSettle();
      await t.tap(find.text('Review').last);
      await t.pumpAndSettle();
      await _tap(t, 'act0_academy_review_leaf_repair_cta');
      expect(_runner(t).selectedTaskId, id);
      expect(_runner(t).runner.selectedPresetId, isNull);
      expect(_runner(t).runner.selectedOption, isNull);
      // Whatever the repair intro shows, the answer itself is still unchosen.
      for (var i = 0; i < 6; i++) {
        if (find
            .byKey(const Key('act0_shell_sizing_confirm_cta'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        final next = find.byKey(const Key('act0_shell_continue_cta'));
        if (next.evaluate().isEmpty) break;
        await _tap(t, 'act0_shell_continue_cta');
      }
      expect(_confirmLabel(t), 'Select one size');
      expect(_confirmEnabled(t), isFalse);
    },
  );
}
