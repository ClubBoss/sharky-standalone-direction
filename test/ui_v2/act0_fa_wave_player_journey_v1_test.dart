import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:poker_analyzer/ui_v2/act0_shell/academy_leaves/act0_academy_home_leaf_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/academy_leaves/act0_academy_practice_leaf_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_academy_runtime_adapter_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learn_path_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_play_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_practice_repair_queue_consumer_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_practice_repair_queue_projection_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_progress_store_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_world_emblem_v1.dart';

const _progressKey = 'act0_shell_progress_v1';
final _store = Act0ProgressStoreV1(
  key: _progressKey,
  isValidPayload: (_) => true,
);

Future<void> _mountShell(
  WidgetTester tester, {
  required Act0ShellTabV1 initialTab,
  Size size = const Size(393, 852),
  double textScale = 1.0,
  bool liveRoomV1 = false,
  Map<String, Object>? prefs,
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
  if (prefs != null) {
    SharedPreferences.setMockInitialValues(prefs);
  }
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
        state: liveRoomV1 ? Act0ShellStateV1.catalog(liveRoomV1: true) : null,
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

Map<String, Object> _cleanPrefs() {
  final world = Act0ShellStateV1.sample.worlds.first;
  return {
    'unrelated_personal_key': 'keep_intact',
    'intake_completed_v1': true,
    'act0_welcome_completed_v1': true,
    _progressKey: jsonEncode({
      'schemaVersion': 18,
      'completedTaskIds': const <String>[],
      'skippedTaskIds': const <String>[],
      'completedLessonIds': const <String>[],
      'selectedWorldId': world.worldId,
      'selectedLessonId': world.lessons.first.lessonId,
      'selectedTaskId': world.lessons.first.taskList.first.taskId,
      'earnedXp': 0,
    }),
  };
}

void main() {
  testWidgets(
    'START-03.BASE: clean profile Home -> lesson -> Back saves resume and restores cleanly',
    (tester) async {
      final firstWorld = Act0ShellStateV1.sample.worlds.first;
      final firstLesson = firstWorld.lessons.first;
      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.home,
        prefs: _cleanPrefs(),
      );

      expect(find.byKey(const Key('act0_academy_home_leaf')), findsOneWidget);
      expect(find.byType(Act0WorldEmblemV1), findsOneWidget);

      await _tapKey(tester, 'act0_academy_home_leaf_cta');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);
      final enteredRunner = tester.widget<Act0LessonRunnerShellV1>(
        find.byType(Act0LessonRunnerShellV1),
      );
      expect(enteredRunner.selectedLessonId, firstLesson.lessonId);

      await _tapKey(tester, 'act0_shell_runner_back');
      expect(find.byKey(const Key('act0_academy_home_leaf')), findsOneWidget);
      expect(find.text('Continue lesson'), findsOneWidget);

      // Re-mount using the persisted SharedPreferences without resetting data.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await _store.flush();

      await tester.pumpWidget(
        const MaterialApp(
          home: Act0ShellPreviewScreenV1(
            initialTab: Act0ShellTabV1.home,
            showPlacementOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Continue lesson'), findsOneWidget);
      await _tapKey(tester, 'act0_academy_home_leaf_cta');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);
      final resumedRunner = tester.widget<Act0LessonRunnerShellV1>(
        find.byType(Act0LessonRunnerShellV1),
      );
      expect(resumedRunner.selectedLessonId, firstLesson.lessonId);

      // Personal unrelated prefs were never touched or wiped.
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('unrelated_personal_key'), 'keep_intact');
    },
  );

  testWidgets(
    'ART-04.SPACING & M-V6.LIVE-ROOM-START: Learn renders both stacked CTAs unconditionally with >=8pt gap',
    (tester) async {
      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.learn,
        liveRoomV1: true,
        prefs: _cleanPrefs(),
      );

      // Create a real open mistake in World 1 so Learn's bottom nextAction CTA
      // ("Repair a mistake · Open Review") renders right above the Live Room CTA.
      await _tapKey(tester, 'act0_shell_current_mission_cta');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);

      var madeMistake = false;
      for (var step = 0; step < 12; step++) {
        final runner = tester.widget<Act0LessonRunnerShellV1>(
          find.byType(Act0LessonRunnerShellV1),
        );
        if (runner.runner.activeTeachingStep == null &&
            runner.runner.phase == Act0LessonPhaseV1.drill &&
            runner.runner.options.any((o) => !o.isCorrect)) {
          final wrong = runner.runner.options.firstWhere((o) => !o.isCorrect);
          await _tapKey(tester, 'act0_shell_option_${wrong.id}');
          madeMistake = true;
          break;
        }
        await _tapKey(tester, 'act0_shell_continue_cta');
      }
      expect(madeMistake, isTrue);

      await _tapKey(tester, 'act0_shell_runner_back');
      expect(find.byType(Act0LearnPathShellV1), findsOneWidget);

      final learnScrollable = find.descendant(
        of: find.byKey(const Key('act0_shell_learn_screen')),
        matching: find.byType(Scrollable),
      );
      final liveRoomEntry = find.byKey(const Key('act0_shell_live_room_v1'));
      final repairNextBtn = find.widgetWithText(
        OutlinedButton,
        'Repair a mistake · Open Review',
      );
      await tester.scrollUntilVisible(
        liveRoomEntry,
        300,
        scrollable: learnScrollable,
      );
      await tester.pumpAndSettle();

      // Unconditional assertion: BOTH real buttons exist, are hit-testable, and have >=8pt gap.
      expect(repairNextBtn, findsOneWidget);
      expect(liveRoomEntry, findsOneWidget);
      expect(repairNextBtn.hitTestable(), findsOneWidget);
      expect(liveRoomEntry.hitTestable(), findsOneWidget);

      final repairRect = tester.getRect(repairNextBtn);
      final liveRect = tester.getRect(liveRoomEntry);
      expect(
        liveRect.top - repairRect.bottom,
        greaterThanOrEqualTo(7.5),
        reason:
            'Stacked Learn CTAs must have clear vertical separation (>= 8pt)',
      );
    },
  );

  testWidgets(
    'M-V6.LIVE-ROOM-START & M-V6.LIVE-ROOM-RETRY: full Live Room miss -> review -> Retry -> graded pass -> completion -> Learn return',
    (tester) async {
      final catalog = Act0ShellStateV1.catalog(liveRoomV1: true);
      final liveTasks = {
        for (final lesson in catalog.liveRoom!.lessons)
          for (final task in lesson.taskList) task.taskId: task,
      };

      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.learn,
        liveRoomV1: true,
        prefs: _cleanPrefs(),
      );

      final learnScrollable = find.descendant(
        of: find.byKey(const Key('act0_shell_learn_screen')),
        matching: find.byType(Scrollable),
      );
      final liveRoomEntry = find.byKey(const Key('act0_shell_live_room_v1'));
      await tester.scrollUntilVisible(
        liveRoomEntry,
        300,
        scrollable: learnScrollable,
      );
      await tester.pumpAndSettle();
      expect(liveRoomEntry.hitTestable(), findsOneWidget);

      await tester.tap(liveRoomEntry);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Act0LearnPathShellV1>(find.byType(Act0LearnPathShellV1))
            .selectedWorldId,
        act0LiveRoomModuleIdV1,
      );

      await _tapKey(tester, 'act0_shell_current_mission_cta');
      Act0LessonRunnerShellV1 currentRunner() =>
          tester.widget<Act0LessonRunnerShellV1>(
            find.byType(Act0LessonRunnerShellV1),
          );

      expect(currentRunner().selectedLessonId, 'verbal_action');
      expect(currentRunner().selectedTaskId, 'live_room_call_first');

      Future<void> answerTask(String taskId, {required bool correct}) async {
        final option = liveTasks[taskId]!.runner.options.firstWhere(
          (o) => o.isCorrect == correct,
        );
        await _tapKey(tester, 'act0_shell_option_${option.id}');
        expect(currentRunner().runner.phase, Act0LessonPhaseV1.review);
        expect(currentRunner().runner.reviewQuality, option.quality);
        await _tapKey(tester, 'act0_shell_feedback_continue_cta');
      }

      // 1. Wrong answer -> review feedback -> Retry CTA returns to drill on same task.
      await answerTask('live_room_call_first', correct: false);
      expect(currentRunner().selectedTaskId, 'live_room_call_first');
      expect(currentRunner().runner.phase, Act0LessonPhaseV1.drill);

      // 2. Graded retry attempt succeeds and advances through the lesson.
      await answerTask('live_room_call_first', correct: true);
      await answerTask('live_room_raise_then_chips', correct: true);
      await answerTask('live_room_spoken_amount', correct: true);
      await answerTask('live_room_speak_first', correct: true);

      // 3. Wrap-up recheck ("One last check" -> Retry) -> graded pass -> completion.
      expect(currentRunner().selectedTaskId, 'live_room_call_first');
      expect(
        currentRunner().runner.activeTeachingStep?.title,
        'One last check',
      );
      expect(currentRunner().runner.activeTeachingStep?.ctaLabel, 'Retry');
      await _tapKey(tester, 'act0_shell_continue_cta');
      await answerTask('live_room_call_first', correct: true);

      // 4. Completion screen -> Continue returns cleanly to Learn.
      expect(find.byType(Act0BlockCompletionShellV1), findsOneWidget);
      await _tapKey(tester, 'act0_shell_block_summary_continue_cta');
      expect(find.byType(Act0BlockCompletionShellV1), findsNothing);
      expect(find.byType(Act0LearnPathShellV1), findsOneWidget);
    },
  );

  testWidgets(
    'Populated Practice -> real completion -> completion notice and working next action',
    (tester) async {
      final firstWorld = Act0ShellStateV1.sample.worlds.first;
      final firstLesson = firstWorld.lessons.first;
      final populatedPrefs = <String, Object>{
        'unrelated_personal_key': 'keep_intact',
        'intake_completed_v1': true,
        'act0_welcome_completed_v1': true,
        _progressKey: jsonEncode({
          'schemaVersion': 18,
          'completedTaskIds': firstLesson.taskList
              .map((t) => t.taskId)
              .toList(growable: false),
          'skippedTaskIds': const <String>[],
          'completedLessonIds': <String>[firstLesson.lessonId],
          'selectedWorldId': firstWorld.worldId,
          'selectedLessonId': firstWorld.lessons[1].lessonId,
          'selectedTaskId': firstWorld.lessons[1].taskList.first.taskId,
          'earnedXp': 20,
        }),
      };

      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.home,
        prefs: populatedPrefs,
      );
      await _tapNavTab(tester, 'Practice');
      expect(
        find.byKey(const Key('act0_academy_practice_leaf')),
        findsOneWidget,
      );

      // Populated Practice exposes a real enabled Start CTA.
      await _tapKey(tester, 'act0_academy_practice_leaf_start');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);

      // Complete every rep in the launched Practice set using real button taps.
      var completedSteps = 0;
      for (var step = 0; step < 30; step++) {
        final runnerFinder = find.byType(Act0LessonRunnerShellV1);
        if (runnerFinder.evaluate().isEmpty) break;
        final runnerWidget = tester.widget<Act0LessonRunnerShellV1>(
          runnerFinder,
        );
        final phase = runnerWidget.runner.phase;
        if (phase == Act0LessonPhaseV1.drill) {
          final correctOption = runnerWidget.runner.options.firstWhere(
            (o) => o.isCorrect,
          );
          await _tapKey(tester, 'act0_shell_option_${correctOption.id}');
          completedSteps++;
        } else if (phase == Act0LessonPhaseV1.review) {
          await _tapKey(tester, 'act0_shell_feedback_continue_cta');
        } else {
          await _tapKey(tester, 'act0_shell_continue_cta');
        }
      }
      expect(
        completedSteps,
        greaterThan(0),
        reason: 'Practice session must evaluate at least one real rep',
      );

      // Returns to Practice hub with completion feedback and a clear next action.
      expect(find.byType(Act0LessonRunnerShellV1), findsNothing);
      expect(
        find.byKey(const Key('act0_academy_practice_leaf')),
        findsOneWidget,
      );
      final completionFinder = find.byKey(
        const Key('act0_academy_practice_leaf_completion'),
      );
      expect(completionFinder, findsOneWidget);
      final nextCtaFinder = find.byKey(const Key('act0_academy_home_leaf_cta'));
      expect(nextCtaFinder, findsOneWidget);

      // Tapping the next action actually routes to the next lesson cleanly.
      await _tapKey(tester, 'act0_academy_home_leaf_cta');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);
    },
  );

  testWidgets(
    'TABLE-05.RETRY-CTA: second miss at 375x812 1.3x stacks secondary action above one full-width primary Retry CTA',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var retried = 0;
      var triedAnother = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 351,
                child: Act0FeedbackShellV1(
                  title: 'Too loose here',
                  quality: Act0FeedbackQualityV1.wrong,
                  sharkyLine: 'Check opener position first.',
                  sharkyMood: Act0SharkyMoodV1.thinking,
                  selectedLabel: 'Call',
                  preferredLabel: 'Fold',
                  betterLabel: 'Fold',
                  reason:
                      'Facing an early-position open with a dominated hand loses chips over time.',
                  nextClueLine: 'Check opener position first.',
                  onContinue: () => retried++,
                  onTryAnotherExample: () => triedAnother++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final primaryFinder = find.byKey(
        const Key('act0_shell_feedback_continue_cta'),
      );
      final anotherFinder = find.byKey(
        const Key('act0_shell_feedback_another_example'),
      );
      expect(primaryFinder, findsOneWidget);
      expect(anotherFinder, findsOneWidget);

      final primaryRect = tester.getRect(primaryFinder);
      final anotherRect = tester.getRect(anotherFinder);
      // Secondary action must be stacked cleanly above the primary Retry CTA,
      // not competing horizontally side-by-side.
      expect(anotherRect.bottom, lessThanOrEqualTo(primaryRect.top));
      expect(primaryRect.height, greaterThanOrEqualTo(44));
      expect(anotherRect.height, greaterThanOrEqualTo(44));
      expect(primaryRect.width, greaterThan(280));

      await tester.tap(primaryFinder);
      await tester.pumpAndSettle();
      expect(retried, 1);

      await tester.tap(anotherFinder);
      await tester.pumpAndSettle();
      expect(triedAnother, 1);
    },
  );

  testWidgets(
    'M-V6.ACADEMY-MAIN: W1-W12 order, 12 emblem assets, current vs locked state, and lesson entry/return',
    (tester) async {
      // All 12 world emblem assets exist on disk and resolve via the emblem mapper.
      for (var w = 1; w <= 12; w++) {
        final assetPath = act0WorldEmblemAssetForWorldV1(w);
        expect(
          assetPath,
          'assets/design/sharky/worlds/world_${w.toString().padLeft(2, '0')}.png',
        );
        expect(File(assetPath!).existsSync(), isTrue);
      }

      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.learn,
        liveRoomV1: true,
        prefs: _cleanPrefs(),
      );

      final learnShell = tester.widget<Act0LearnPathShellV1>(
        find.byType(Act0LearnPathShellV1),
      );
      final numberedWorlds = learnShell.worlds
          .where((w) => w.worldId != act0LiveRoomModuleIdV1)
          .toList();
      expect(numberedWorlds.length, 12);
      for (var i = 0; i < 12; i++) {
        expect(numberedWorlds[i].worldNumber, i + 1);
      }
      expect(numberedWorlds.first.status, Act0WorldStateV1.current);
      expect(numberedWorlds.first.isSelectable, isTrue);
      for (var i = 1; i < 12; i++) {
        expect(numberedWorlds[i].status, Act0WorldStateV1.locked);
        expect(numberedWorlds[i].isSelectable, isFalse);
      }

      // Open W1 lesson from Learn and return back cleanly.
      await _tapKey(tester, 'act0_shell_current_mission_cta');
      expect(find.byType(Act0LessonRunnerShellV1), findsOneWidget);
      await _tapKey(tester, 'act0_shell_runner_back');
      expect(find.byType(Act0LearnPathShellV1), findsOneWidget);
    },
  );

  testWidgets(
    'Practice empty/locked onOpenLearn wiring, 375pt 1.3x repair CTA stacking, and NextActionCard non-truncation',
    (tester) async {
      // 1. Runtime adapter forwards onOpenLearn cleanly on empty/locked Practice.
      var openedLearn = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => act0AcademyPracticeRuntimeV1(
                context,
                isCurrent: () => true,
                onOpenLearn: () => openedLearn++,
                legacy: Act0PlayShellV1(
                  groups: const [],
                  recommendedGroupId: 'daily',
                  recommendedTitle: 'Daily mix',
                  recommendedSubtitle: 'Play a lesson first.',
                  recommendedReasonLabel: '',
                  recommendedOutcome: '',
                  recommendedOutcomeLead: '',
                  masteryLabel: '',
                  onStartGroup: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapKey(tester, 'act0_academy_practice_leaf_empty_learn');
      expect(openedLearn, 1);

      // 2. Populated Practice repair row at 375x812 1.3x stacks full-width CTA
      // below text with >=44pt touch target and no NextActionCard ellipsis cap.
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var launchedRepair = 0;
      const repairItem = Act0PracticeRepairQueueItemViewModelV1(
        itemId: 'r1',
        title: 'Pot odds on the turn',
        detail: 'Compare the call price against the total pot before calling.',
        actionLine: '1 rep to clear',
        isPinned: true,
        launchTarget: Act0PracticeRepairQueueLaunchTargetV1(
          worldId: 'world_1',
          lessonId: 'lesson_1',
          taskId: 'task_1',
          source: 'active_repair_v1',
          targetType: act0PracticeRepairQueueTargetTypeActiveRepairV1,
        ),
        launchRequest: Act0PracticeRepairQueueLaunchRequestV1(
          targetType: act0PracticeRepairQueueTargetTypeActiveRepairV1,
          sourceType: act0PracticeRepairQueueSourceActiveRepairV1,
          sourceTaskId: 'task_1',
          repairTaskId: 'task_1_repair',
          repairFocusKey: 'focus',
          queueItemId: 'r1',
          targetWorldId: 'world_1',
          targetLessonId: 'lesson_1',
          targetTaskId: 'task_1',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: Act0AcademyPracticeLeafV1(
              input: Act0AcademyPracticeLeafInputV1(
                groups: const [],
                recommendedGroupId: 'weak_spots',
                recommendedTitle: 'Weak spots',
                recommendedSubtitle: 'Fix your recent miss.',
                onStartGroup: (_) {},
                nextAction: Act0AcademyHomeNextActionV1(
                  title: 'Understanding Blind Positions and Table Order',
                  subtitle: 'Continue from Step 2 of 4 in your current lesson.',
                  ctaLabel: 'Continue lesson',
                  onPressed: () {},
                ),
                repairQueue: Act0PracticeRepairQueueConsumerV1(
                  items: [repairItem],
                ),
                onLaunchRepair: (_) => launchedRepair++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final nextTitleWidget = tester.widget<Text>(
        find.byKey(const Key('act0_academy_home_leaf_next_title')),
      );
      expect(nextTitleWidget.maxLines, isNull);
      expect(nextTitleWidget.overflow, isNull);

      final repairCta = find.byKey(
        const Key('act0_academy_practice_leaf_repair_cta_r1'),
      );
      expect(repairCta, findsOneWidget);
      await tester.ensureVisible(repairCta);
      await tester.pumpAndSettle();
      final repairCtaRect = tester.getRect(repairCta);
      expect(repairCtaRect.height, greaterThanOrEqualTo(44));
      expect(repairCtaRect.width, greaterThan(280));

      await tester.tap(repairCta);
      await tester.pumpAndSettle();
      expect(launchedRepair, 1);
    },
  );

  testWidgets(
    'RESULT-01.FIRST-REMINDER remains unactivated when no runtime caller is wired',
    (tester) async {
      await _mountShell(
        tester,
        initialTab: Act0ShellTabV1.home,
        prefs: _cleanPrefs(),
      );
      await _tapNavTab(tester, 'Practice');
      // Confirm Practice tab renders and switching back to Learn works cleanly.
      expect(
        find.byKey(const Key('act0_academy_practice_leaf')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('act0_first_lesson_reminder_yes')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('act0_first_lesson_reminder_no')),
        findsNothing,
      );
      await _tapNavTab(tester, 'Learn');
      expect(find.byType(Act0LearnPathShellV1), findsOneWidget);
    },
  );
}
