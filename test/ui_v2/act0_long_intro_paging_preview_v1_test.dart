import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_instruction_content_policy_v1.dart';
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

String _label(WidgetTester t) => t
    .widget<Text>(
      find
          .descendant(
            of: find.byKey(const Key('act0_shell_continue_cta')),
            matching: find.byType(Text),
          )
          .first,
    )
    .data!;

Future<List<String>> _readPages(
  WidgetTester t,
  Size size, {
  int maxPages = 12,
}) async {
  final pages = <String>[];
  for (var i = 0; i < maxPages; i++) {
    final pos = _supportPosition(t);
    final text = t
        .widget<Text>(find.byKey(const Key('act0_learning_scene_v3_support')))
        .data!;
    pages.add(text);
    debugPrint(
      'PROBE page${i + 1} len=${text.length} extent=${pos.maxScrollExtent.round()} '
      'window=${pos.viewportDimension.round()} label=${_label(t)}',
    );
    final cta = find.byKey(const Key('act0_shell_continue_cta'));
    expect(t.getRect(cta).bottom, lessThanOrEqualTo(size.height));
    if (i == maxPages - 1 || _label(t) != 'Next') break;
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await t.tap(cta);
    await t.pumpAndSettle();
  }
  return pages;
}

void main() {
  tearDown(() => Act0LongIntroPagingPreviewV1.enabled = false);

  for (final id in const [
    'w5_semi_bluff_intro',
    'w2_narrow_three_bet_intro',
    'w6_continuation_bet_intro',
  ]) {
    for (final c in const [
      (Size(393, 852), 1.0),
      (Size(430, 932), 1.0),
      (Size(375, 667), 1.3),
    ]) {
      testWidgets('paged long intro $id at ${c.$1.width} @${c.$2}', (t) async {
        // Current behaviour first: one page, text behind a scroll window.
        await _open(t, id, c.$1, textScale: c.$2);
        final before = await _readPages(t, c.$1, maxPages: 1);
        final original = before.first.replaceAll(RegExp(r'\s+'), ' ').trim();
        // Preview: one meaning block at a time, same words, Next on screen.
        await t.pumpWidget(const SizedBox());
        Act0LongIntroPagingPreviewV1.enabled = true;
        final pagesCount = act0PagedLongIntroV1(original).length;
        expect(pagesCount, greaterThan(1));
        await _open(t, id, c.$1, textScale: c.$2);
        final pages = await _readPages(t, c.$1, maxPages: pagesCount);
        expect(pages.length, pagesCount);
        expect(
          pages.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
          original,
        );
      });
    }
  }

  test(
    'short intros stay a single untouched page, flag off changes nothing',
    () {
      const short = 'Bet when ahead. Check when behind.';
      Act0LongIntroPagingPreviewV1.enabled = true;
      expect(act0PagedLongIntroV1(short), [short]);
      Act0LongIntroPagingPreviewV1.enabled = false;
      final long = List.filled(
        12,
        'A semi-bluff is a bet with a draw.',
      ).join(' ');
      expect(act0PagedLongIntroV1(long), [long]);
    },
  );
}
