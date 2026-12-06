import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/app_root.dart';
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
  await _mount(t, textScale);
  await t.tap(find.text('Learn').last);
  await t.pumpAndSettle();
  await _tap(t, 'act0_shell_current_mission_cta');
  expect(_runner(t).selectedTaskId, source);
}

Future<void> _mount(WidgetTester t, double textScale) async {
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

String _cta(WidgetTester t) {
  final f = find.descendant(
    of: find.byKey(const Key('act0_shell_feedback_continue_cta')),
    matching: find.byType(Text),
  );
  return f.evaluate().isEmpty ? '<none>' : t.widget<Text>(f.first).data!;
}

Future<Map> _saved() async {
  final p = await SharedPreferences.getInstance();
  return jsonDecode(p.getString('act0_shell_progress_v1')!) as Map;
}

int _len(Map m, String key) => (m[key] as List?)?.length ?? 0;

Future<void> _restart(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pumpAndSettle();
  await t.pumpWidget(const AppRoot());
  await t.pumpAndSettle();
  await t.runAsync(
    () async => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await t.pumpAndSettle();
}

Future<void> _resume(WidgetTester t) async {
  await t.tap(find.text('Learn').last);
  await t.pumpAndSettle();
  await _tap(t, 'act0_shell_current_mission_cta');
}

Future<void> _miss(WidgetTester t) async {
  await _pick(t, correct: false);
  await _tap(t, 'act0_shell_sizing_confirm_cta');
}

void main() {
  // Retry rule: the first miss earns one meaningful retry, the second miss
  // continues the lesson. Both must survive a full app restart, because the
  // ladder is rebuilt from saved evidence rather than kept in memory.
  testWidgets('restart after the first miss still offers Try same clue', (
    t,
  ) async {
    final id = _taskIdEndingWith('dry_size');
    await _open(t, id, const Size(393, 852));
    await _miss(t);
    final before = await _saved();
    await _restart(t);
    final after = await _saved();
    expect(after['earnedXp'], before['earnedXp']);
    expect(_len(after, 'learningEvidenceHistory'), 1);
    expect(_len(after, 'reviewMistakeHistory'), 1);
    await _resume(t);
    expect(_runner(t).selectedTaskId, id);
    expect(_cta(t), 'Try same clue');
  });

  testWidgets('restart after the second miss continues the lesson, once', (
    t,
  ) async {
    final id = _taskIdEndingWith('dry_size');
    await _open(t, id, const Size(393, 852));
    await _miss(t);
    await _tap(t, 'act0_shell_feedback_continue_cta');
    await _miss(t);
    expect(_cta(t), 'Continue lesson');
    final before = await _saved();
    await _restart(t);
    final after = await _saved();
    expect(after['earnedXp'], before['earnedXp']);
    expect(_len(after, 'learningEvidenceHistory'), 2);
    expect(_len(after, 'reviewMistakeHistory'), 1);
    await _resume(t);
    expect(_runner(t).selectedTaskId, id);
    expect(_cta(t), 'Continue lesson');
    expect(
      find.byKey(const Key('act0_shell_sizing_confirm_cta')),
      findsNothing,
    );
  });

  testWidgets('leaving after the second miss and returning keeps Continue', (
    t,
  ) async {
    final id = _taskIdEndingWith('dry_size');
    await _open(t, id, const Size(393, 852));
    await _miss(t);
    await _tap(t, 'act0_shell_feedback_continue_cta');
    await _miss(t);
    await t.tap(find.byKey(const Key('act0_shell_runner_back')));
    await t.pumpAndSettle();
    await _resume(t);
    expect(_runner(t).selectedTaskId, id);
    expect(_cta(t), 'Continue lesson');
    expect(_len(await _saved(), 'reviewMistakeHistory'), 1);
  });

  testWidgets(
    'seat choice: two misses, Continue, then Review reopens it clean',
    (t) async {
      const id = 'positions_utg';
      await _open(t, id, const Size(393, 852));
      for (var k = 0; k < 2; k++) {
        await pumpSourceChoreographyToDecisionV1(t, _runner(t).runner.table);
        final wrongs = _runner(
          t,
        ).runner.options.where((o) => !o.isCorrect).toList();
        await _tap(
          t,
          'act0_shell_seat_button_${wrongs[k % wrongs.length].seatId}',
        );
        if (k == 0) {
          expect(_cta(t), 'Try same clue');
          await _tap(t, 'act0_shell_feedback_continue_cta');
          expect(_runner(t).runner.selectedOptionId, isNull);
        }
      }
      expect(_cta(t), 'Continue lesson');
      final xp = (await _saved())['earnedXp'];
      await _tap(t, 'act0_shell_feedback_continue_cta');
      await t.tap(find.byKey(const Key('act0_shell_runner_back')));
      await t.pumpAndSettle();
      await t.tap(find.text('Review').last);
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('act0_academy_review_leaf_repair_cta')),
        findsOneWidget,
      );
      await _tap(t, 'act0_academy_review_leaf_repair_cta');
      expect(_runner(t).selectedTaskId, id);
      expect(_runner(t).runner.selectedOptionId, isNull);
      expect(_runner(t).runner.selectedOption, isNull);
      final saved = await _saved();
      expect(saved['earnedXp'], xp);
      expect(_len(saved, 'reviewMistakeHistory'), 1);
    },
  );
}
