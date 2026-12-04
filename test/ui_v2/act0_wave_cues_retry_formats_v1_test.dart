import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:poker_analyzer/ui_v2/act0_shell/academy_leaves/act0_academy_review_leaf_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learn_path_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_progress_store_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_starting_hands_reference_v1.dart';

const _progressKey = 'act0_shell_progress_v1';
final _store = Act0ProgressStoreV1(
  key: _progressKey,
  isValidPayload: (_) => true,
);

Map<String, Object> _cleanPrefsForWorld({
  String? worldId,
  String? lessonId,
  String? taskId,
  List<String> completedTaskIds = const <String>[],
  List<String> completedLessonIds = const <String>[],
  List<String> completedWorldIds = const <String>[],
}) {
  final world = Act0ShellStateV1.sample.worlds.first;
  return {
    'unrelated_personal_key': 'keep_intact',
    'intake_completed_v1': true,
    'act0_welcome_completed_v1': true,
    _progressKey: jsonEncode({
      'schemaVersion': 18,
      'completedTaskIds': completedTaskIds,
      'skippedTaskIds': const <String>[],
      'completedLessonIds': completedLessonIds,
      'completedWorldIds': completedWorldIds,
      'selectedWorldId': worldId ?? world.worldId,
      'selectedLessonId': lessonId ?? world.lessons.first.lessonId,
      'selectedTaskId': taskId ?? world.lessons.first.taskList.first.taskId,
      'earnedXp': 0,
    }),
  };
}

Future<void> _mountShell(
  WidgetTester tester, {
  required Act0ShellTabV1 initialTab,
  required Size size,
  required double textScale,
  required Map<String, Object> prefs,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _store.flush();
  });
  SharedPreferences.setMockInitialValues(prefs);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Act0ShellPreviewScreenV1(
        initialTab: initialTab,
        showPlacementOnStart: false,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  expect(finder, findsOneWidget, reason: 'Expected widget with key $key');
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(
    finder.hitTestable(),
    findsOneWidget,
    reason: 'Expected $key to be hit-testable',
  );
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapNavTab(WidgetTester tester, String label) async {
  final target = find.descendant(
    of: find.byKey(const Key('act0_shell_bottom_nav')),
    matching: find.text(label),
  );
  expect(target, findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final spec in <(String, Size, double)>[
    ('393x852 @1.0x', const Size(393, 852), 1.0),
    ('430x932 @1.0x', const Size(430, 932), 1.0),
    ('375x812 @1.3x', const Size(375, 812), 1.3),
  ]) {
    final (label, size, scale) = spec;
    testWidgets(
      'TABLE-05.RETRY-CTA & TABLE-03.CUES ($label): miss -> retry -> second miss -> continue -> Review -> separate successful repair',
      (tester) async {
        await _mountShell(
          tester,
          initialTab: Act0ShellTabV1.learn,
          size: size,
          textScale: scale,
          prefs: _cleanPrefsForWorld(),
        );

        await _tapKey(tester, 'act0_shell_current_mission_cta');
        expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);

        // Advance through initial theory steps until the first graded drill task.
        Act0LessonRunnerShellV1 runner() => tester
            .widget<Act0LessonRunnerShellV1>(find.byType(Act0LessonRunnerShellV1));
        for (var i = 0; i < 12; i++) {
          if (runner().runner.activeTeachingStep == null &&
              runner().runner.phase == Act0LessonPhaseV1.drill &&
              runner().runner.options.any((o) => !o.isCorrect)) {
            break;
          }
          await _tapKey(tester, 'act0_shell_continue_cta');
        }
        expect(runner().runner.phase, Act0LessonPhaseV1.drill);
        final missedTaskId = runner().selectedTaskId;
        final wrongOption = runner().runner.options.firstWhere(
          (o) => !o.isCorrect,
        );

        // 1. FIRST MISS: non-color wrong icon + "MISSED CLUE" + reachable Retry CTA.
        await _tapKey(tester, 'act0_shell_option_${wrongOption.id}');
        expect(runner().runner.phase, Act0LessonPhaseV1.review);
        final firstPurpose = tester
            .widget<Text>(find.byKey(const Key('act0_integrated_scene_purpose')))
            .data;
        expect(firstPurpose, 'MISSED CLUE');
        final firstIcon = tester.widget<Icon>(
          find.byKey(const Key('act0_learning_scene_v3_grade_icon')),
        );
        expect(firstIcon.icon, Icons.close_rounded);

        final retryCta = find.byKey(
          const Key('act0_shell_feedback_continue_cta'),
        );
        expect(retryCta, findsOneWidget);
        expect(tester.getRect(retryCta).height, greaterThanOrEqualTo(44));

        // 2. RETRY -> SECOND MISS: Retry launches the same-clue retry/repair spot;
        //    missing again shows distinct "STILL MISSED · SAVED FOR REVIEW" + "Continue lesson".
        await _tapKey(tester, 'act0_shell_feedback_continue_cta');
        expect(runner().runner.phase, Act0LessonPhaseV1.drill);
        final secondWrongOption = runner().runner.options.firstWhere(
          (o) => !o.isCorrect,
        );
        await _tapKey(tester, 'act0_shell_option_${secondWrongOption.id}');
        expect(runner().runner.phase, Act0LessonPhaseV1.review);
        final secondPurpose = tester
            .widget<Text>(find.byKey(const Key('act0_integrated_scene_purpose')))
            .data;
        expect(secondPurpose, 'STILL MISSED · SAVED FOR REVIEW');
        expect(secondPurpose, isNot(equals(firstPurpose)));
        final secondIcon = tester.widget<Icon>(
          find.byKey(const Key('act0_learning_scene_v3_grade_icon')),
        );
        expect(secondIcon.icon, Icons.close_rounded);
        expect(find.text('Continue lesson'), findsOneWidget);

        // 3. CONTINUE LESSON -> BACK -> REVIEW -> SEPARATE INDEPENDENT REPAIR.
        await _tapKey(tester, 'act0_shell_feedback_continue_cta');
        await _tapKey(tester, 'act0_shell_runner_back');
        expect(find.byType(Act0LearnPathShellV1), findsOneWidget);

        await _tapNavTab(tester, 'Review');
        expect(find.byType(Act0AcademyReviewLeafV1), findsOneWidget);
        await _tapKey(tester, 'act0_academy_home_leaf_cta');
        expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);

        // Advance any teaching step on the repair spot, then answer correctly.
        for (var i = 0; i < 6; i++) {
          if (runner().runner.activeTeachingStep == null &&
              runner().runner.phase == Act0LessonPhaseV1.drill) {
            break;
          }
          await _tapKey(tester, 'act0_shell_continue_cta');
        }
        final repairCorrect = runner().runner.options.firstWhere(
          (o) => o.isCorrect,
        );
        await _tapKey(tester, 'act0_shell_option_${repairCorrect.id}');
        expect(runner().runner.phase, Act0LessonPhaseV1.review);

        final repairedPurpose = tester
            .widget<Text>(find.byKey(const Key('act0_integrated_scene_purpose')))
            .data;
        expect(repairedPurpose, isNot(equals(firstPurpose)));
        expect(repairedPurpose, isNot(equals(secondPurpose)));
        final repairedIcon = tester.widget<Icon>(
          find.byKey(const Key('act0_learning_scene_v3_grade_icon')),
        );
        expect(
          repairedIcon.icon,
          anyOf(Icons.verified_rounded, Icons.check_circle_outline_rounded),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final spec in <(String, Size, double)>[
    ('393x852 @1.0x', const Size(393, 852), 1.0),
    ('375x812 @1.3x', const Size(375, 812), 1.3),
  ]) {
    final (label, size, scale) = spec;
    testWidgets(
      'LESSON-01.FORMATS & ART-04.COMPONENT-STATES ($label): Grid (Starting hands), Diagram (orientation), Formula (outs), and Card (hint sheet)',
      (tester) async {
        // 1. GRID FORMAT: Starting hands 13x13 chart + non-color selected seat chip.
        await _mountShell(
          tester,
          initialTab: Act0ShellTabV1.learn,
          size: size,
          textScale: scale,
          prefs: _cleanPrefsForWorld(),
        );
        await _tapKey(tester, 'act0_learn_starting_hands');
        expect(find.byType(Act0StartingHandsReferenceV1), findsOneWidget);

        // Non-color checkmark distinguishes selected seat chip (UTG -> BTN).
        final utgChip = find.byKey(const Key('act0_starting_hands_seat_utg'));
        final btnChip = find.byKey(const Key('act0_starting_hands_seat_btn'));
        expect(
          find.descendant(of: utgChip, matching: find.byIcon(Icons.check_rounded)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: btnChip, matching: find.byIcon(Icons.check_rounded)),
          findsNothing,
        );
        await tester.tap(btnChip);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: btnChip, matching: find.byIcon(Icons.check_rounded)),
          findsOneWidget,
        );
        // Non-color cell text present inside grid.
        expect(find.byKey(const Key('act0_starting_hand_AA')), findsOneWidget);
        expect(find.text('AA\nraise'), findsOneWidget);

        await _tapKey(tester, 'act0_starting_hands_close');
        expect(find.byType(Act0StartingHandsReferenceV1), findsNothing);

        // 2. DIAGRAM FORMAT (table orientation theory) + CARD FORMAT (Need a hint? sheet).
        await _tapKey(tester, 'act0_shell_current_mission_cta');
        expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);
        // Theory diagram step shows prompt + reachable Next/Continue CTA.
        expect(
          find.byKey(const Key('act0_integrated_scene_prompt')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('act0_shell_continue_cta')), findsOneWidget);

        // Advance through W1 lesson 1 until a drill step exposes the theory recall hint card.
        Act0LessonRunnerShellV1 runner() => tester
            .widget<Act0LessonRunnerShellV1>(find.byType(Act0LessonRunnerShellV1));
        final hintCta = find.byKey(const Key('act0_shell_theory_recall_cta'));
        for (var i = 0; i < 16; i++) {
          if (hintCta.evaluate().isNotEmpty) break;
          if (runner().runner.activeTeachingStep != null ||
              runner().runner.phase == Act0LessonPhaseV1.theory) {
            await _tapKey(tester, 'act0_shell_continue_cta');
          } else if (runner().runner.phase == Act0LessonPhaseV1.review) {
            await _tapKey(tester, 'act0_shell_feedback_continue_cta');
          } else {
            final correct = runner().runner.options.firstWhere(
              (o) => o.isCorrect,
            );
            await _tapKey(tester, 'act0_shell_option_${correct.id}');
          }
        }
        expect(hintCta, findsOneWidget);
        await tester.ensureVisible(hintCta);
        await tester.pumpAndSettle();
        await tester.tap(hintCta);
        await tester.pumpAndSettle();
        final recallSheet = find.byKey(
          const Key('act0_shell_theory_recall_sheet'),
        );
        expect(recallSheet, findsOneWidget);
        expect(
          find.descendant(of: recallSheet, matching: find.byType(Text)),
          findsWidgets,
        );
        final closeHint = find.byKey(
          const Key('act0_shell_theory_recall_close_cta'),
        );
        expect(tester.getRect(closeHint).height, greaterThanOrEqualTo(44));
        await tester.tap(closeHint);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('act0_shell_theory_recall_sheet')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'LESSON-01.FORMATS (375x812 @1.3x): Formula lesson (W6 outs_improvement) renders readable hierarchy and reachable Next CTA',
    (tester) async {
      final worlds = Act0ShellStateV1.sample.worlds;
      final formulaWorld = worlds.firstWhere(
        (w) => w.lessons.any((l) => l.lessonId == 'outs_improvement'),
      );
      final formulaLesson = formulaWorld.lessons.firstWhere(
        (l) => l.lessonId == 'outs_improvement',
      );
      final priorCompletedTasks = <String>[
        for (final w in worlds.where(
          (w) => w.worldNumber < formulaWorld.worldNumber,
        ))
          for (final l in w.lessons)
            for (final t in l.taskList) t.taskId,
        for (final l in formulaWorld.lessons.takeWhile(
          (l) => l.lessonId != 'outs_improvement',
        ))
          for (final t in l.taskList) t.taskId,
      ];
      final priorCompletedLessons = <String>[
        for (final w in worlds.where(
          (w) => w.worldNumber < formulaWorld.worldNumber,
        ))
          for (final l in w.lessons) l.lessonId,
        for (final l in formulaWorld.lessons.takeWhile(
          (l) => l.lessonId != 'outs_improvement',
        ))
          l.lessonId,
      ];
      final priorCompletedWorlds = <String>[
        for (final w in worlds.where(
          (w) => w.worldNumber < formulaWorld.worldNumber,
        ))
          w.worldId,
      ];

      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.learn,
        size: const Size(375, 812),
        textScale: 1.3,
        prefs: _cleanPrefsForWorld(
          worldId: formulaWorld.worldId,
          lessonId: formulaLesson.lessonId,
          taskId: formulaLesson.taskList.first.taskId,
          completedTaskIds: priorCompletedTasks,
          completedLessonIds: priorCompletedLessons,
          completedWorldIds: priorCompletedWorlds,
        ),
      );

      await _tapKey(tester, 'act0_shell_current_mission_cta');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);
      final runner = tester.widget<Act0LessonRunnerShellV1>(
        find.byType(Act0LessonRunnerShellV1),
      );
      expect(runner.selectedLessonId, 'outs_improvement');
      expect(
        find.byKey(const Key('act0_integrated_scene_prompt')),
        findsOneWidget,
      );
      final nextCta = find.byKey(const Key('act0_shell_continue_cta'));
      expect(nextCta, findsOneWidget);
      expect(tester.getRect(nextCta).height, greaterThanOrEqualTo(44));
      await _tapKey(tester, 'act0_shell_continue_cta');
      expect(tester.takeException(), isNull);
    },
  );
}
