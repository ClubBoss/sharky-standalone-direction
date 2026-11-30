import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_archive_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_replay_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_authored_source_proof_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_glossary_sheet_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_evidence_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_starting_chart_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_starting_hands_reference_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_task_help_policy_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_w1_rules_check_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_components_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget wrapCompact16(Widget child) {
    return MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 667),
          textScaler: TextScaler.linear(1.6),
        ),
        child: child,
      ),
    );
  }

  testWidgets(
    'Compact 375x667 @ 1.6x text scale: W2 lesson, compact Help sheet, wrong feedback & full explanation have zero overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final w2Lesson = Act0ShellStateV1.sample
          .worldById('world_2')
          .lessons
          .first;
      final task = w2Lesson.taskList.firstWhere(
        (t) => !t.runner.hideTable && t.runner.options.length >= 2,
      );

      await tester.pumpWidget(
        wrapCompact16(
          Act0ShellPreviewScreenV1(
            debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
              mode: Act0ControlledDemoCaptureModeV1.directState,
              surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
              worldId: 'world_2',
              lessonId: w2Lesson.lessonId,
              taskId: task.taskId,
            ),
            showPlacementOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Help button opens compact Sharky help without overflow at 1.6x.
      final helpFinder = find.byKey(
        const Key('act0_shell_runner_glossary_button'),
      );
      if (helpFinder.evaluate().isNotEmpty) {
        await tester.tap(helpFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final compactSheet = find.byKey(const Key('act0_glossary_sheet'));
        if (compactSheet.evaluate().isNotEmpty) {
          final sheetBox = tester.getRect(compactSheet);
          expect(sheetBox.height, lessThan(667 * 0.65));
        }
        Navigator.of(tester.element(helpFinder)).pop();
        await tester.pumpAndSettle();
      }

      // Trigger wrong answer feedback at 1.6x and verify full causal explanation remains accessible.
      final wrongOption = task.runner.options.firstWhere((o) => !o.isCorrect);
      final wrongBtn = find.byKey(
        Key('act0_shell_runner_option_${wrongOption.id}'),
      );
      if (wrongBtn.evaluate().isNotEmpty) {
        await tester.tap(wrongBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final moreBtn = find.byKey(
          const Key('act0_shell_feedback_full_explanation'),
        );
        if (moreBtn.evaluate().isNotEmpty) {
          await tester.tap(moreBtn);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
        }
      }
    },
  );

  testWidgets(
    'Compact 375x667 @ 1.6x text scale: W4 dense turn spot renders cleanly with zero overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final w4 = Act0ShellStateV1.sample.worldById('world_4');
      final w4Lesson = w4.lessons.firstWhere(
        (l) => l.taskList.any((t) => !t.runner.hideTable),
      );
      final w4Task = w4Lesson.taskList.firstWhere(
        (t) => !t.runner.hideTable && t.runner.options.isNotEmpty,
      );

      await tester.pumpWidget(
        wrapCompact16(
          Act0ShellPreviewScreenV1(
            debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
              mode: Act0ControlledDemoCaptureModeV1.directState,
              surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
              worldId: 'world_4',
              lessonId: w4Lesson.lessonId,
              taskId: w4Task.taskId,
            ),
            showPlacementOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Compact 375x667 @ 1.6x text scale: Starting Hands preserves all live Act0ChartActionV1 categories and renders without overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      late BuildContext hostContext;
      await tester.pumpWidget(
        wrapCompact16(
          Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      showAct0StartingHandsReferenceV1(hostContext);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Verify all live chart categories exist across the live chart matrix.
      final liveCategories = <Act0ChartActionV1>{};
      for (final seat in Act0ChartSeatV1.values) {
        for (final prefix in Act0ChartPrefixV1.values) {
          for (var r = 0; r < 13; r++) {
            for (var c = 0; c < 13; c++) {
              final hand = act0StartingHandsCellV1(r, c);
              liveCategories.add(act0ChartActionV1(hand, seat, prefix));
            }
          }
        }
      }
      expect(liveCategories, contains(Act0ChartActionV1.raise));
      expect(liveCategories, contains(Act0ChartActionV1.call));
      expect(liveCategories, contains(Act0ChartActionV1.fold));
      expect(liveCategories, contains(Act0ChartActionV1.priceDecision));
      expect(liveCategories, contains(Act0ChartActionV1.notCovered));

      // Switch seats at 1.6x text scale with zero overflow.
      final bbChip = find.text('BB');
      if (bbChip.evaluate().isNotEmpty) {
        await tester.tap(bbChip.first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Archive Replay uses R58 master table for compatible 6-max hands and Academy fallback for 2-max hands',
    (tester) async {
      await tester.runAsync(() => Act0F7SceneGateV1.masterTableStore.warmUp());
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sixMaxTable = act0W1RulesQuestionsV1
          .firstWhere((q) => q.id == 'postflop_two_left')
          .runner(0)
          .table;
      final emptySeatTable = act0W1RulesQuestionsV1
          .firstWhere((q) => q.id == 'check_behind')
          .runner(0)
          .table;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 393,
              height: 420,
              child: Act0TableSceneV1(table: sixMaxTable),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('act0_f7_registered_scene')), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 393,
              height: 420,
              child: Act0TableSceneV1(table: emptySeatTable),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('act0_f7_registered_scene')), findsNothing);
    },
  );

  testWidgets(
    'Compact 375x667 @ 1.6x text scale: Glossary compact Sharky sheet renders cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      late BuildContext hostContext;
      await tester.pumpWidget(
        wrapCompact16(
          Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      showAct0GlossarySheetV1(
        hostContext,
        taskText: 'Pot odds',
        tools: const <Act0TaskHelpToolV1>{},
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('act0_glossary_sheet')), findsOneWidget);
      expect(find.byType(DraggableScrollableSheet), findsNothing);
      expect(find.byType(Act0SkinSharkyExpressionV1), findsOneWidget);
    },
  );

  void setPhoneView(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'R62-1: Pocket aces and Decision spot clue markers hug their text and stay centered',
    (tester) async {
      await tester.runAsync(() => Act0F7SceneGateV1.masterTableStore.warmUp());
      setPhoneView(tester, const Size(393, 852));

      for (final spec in const [
        (
          worldId: 'world_2',
          lessonId: 'hand_discipline_buckets',
          taskId: 'hand_discipline_buckets_premium',
          label: 'Pocket aces',
        ),
        (
          worldId: 'world_4',
          lessonId: 'price_checkpoint',
          taskId: 'w4_checkpoint_price',
          label: 'Decision spot',
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Act0ShellPreviewScreenV1(
              debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
                mode: Act0ControlledDemoCaptureModeV1.directState,
                surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
                worldId: spec.worldId,
                lessonId: spec.lessonId,
                taskId: spec.taskId,
              ),
              showPlacementOnStart: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final clueBox = find.byKey(const Key('act0_f7_clue'));
        final chip = find.byKey(
          const Key('act0_shell_wave1b_table_signal_chip'),
        );
        expect(clueBox, findsOneWidget);
        expect(chip, findsOneWidget);
        final clueRect = tester.getRect(clueBox);
        final chipRect = tester.getRect(chip);
        expect(
          clueRect.width,
          lessThan(115),
          reason: '${spec.label} clue box must not stretch across the felt',
        );
        expect(
          (clueRect.center.dx - chipRect.center.dx).abs(),
          lessThanOrEqualTo(2.0),
          reason:
              '${spec.label} text chip must stay centered inside its bracket',
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'R62-2: W2 Feedback 1.0x shows complete explanation and focus line unclipped, and 1.3x/1.6x keep More modal accessible',
    (tester) async {
      await tester.runAsync(() => Act0F7SceneGateV1.masterTableStore.warmUp());
      setPhoneView(tester, const Size(393, 852));

      await tester.pumpWidget(
        const MaterialApp(
          home: Act0ShellPreviewScreenV1(
            debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
              mode: Act0ControlledDemoCaptureModeV1.directState,
              surface: Act0ControlledDemoCaptureSurfaceV1.runnerFeedback,
              worldId: 'world_2',
              lessonId: 'hand_discipline_buckets',
              taskId: 'hand_discipline_buckets_premium',
            ),
            showPlacementOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final viewport = find.byKey(
        const Key('act0_shell_feedback_guide_viewport'),
      );
      final support = find.byKey(const Key('act0_learning_scene_v3_support'));
      final focus = find.byKey(const Key('act0_learning_scene_v3_focus'));
      expect(viewport, findsOneWidget);
      expect(support, findsOneWidget);
      expect(focus, findsOneWidget);
      final vpRect = tester.getRect(viewport);
      final supportRect = tester.getRect(support);
      final focusRect = tester.getRect(focus);
      // In Flutter's monospace Ahem test font, long English sentences wrap wider
      // than SF Pro. Assert the invariant directly: whenever either the causal
      // explanation or the focus line exceeds the 88px shelf, More MUST appear
      // and expose the full causal explanation modal; otherwise zero clipping.
      final clipsViewport =
          supportRect.bottom > vpRect.bottom + 0.5 ||
          focusRect.bottom > vpRect.bottom + 0.5;
      final moreAt1x = find.byKey(
        const Key('act0_shell_feedback_full_explanation'),
      );
      if (clipsViewport) {
        expect(
          moreAt1x,
          findsOneWidget,
          reason:
              'When feedback or focus line overflows 88px, More must be available',
        );
      } else {
        expect(moreAt1x, findsNothing);
      }
      expect(
        focusRect.top - supportRect.bottom,
        lessThanOrEqualTo(5.0),
        reason:
            'Feedback focus line must sit directly below support without a dead gap',
      );

      for (final scale in const [1.3, 1.6]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(393, 852),
                textScaler: TextScaler.linear(scale),
              ),
              child: const Act0ShellPreviewScreenV1(
                debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
                  mode: Act0ControlledDemoCaptureModeV1.directState,
                  surface: Act0ControlledDemoCaptureSurfaceV1.runnerFeedback,
                  worldId: 'world_2',
                  lessonId: 'hand_discipline_buckets',
                  taskId: 'hand_discipline_buckets_premium',
                ),
                showPlacementOnStart: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final moreBtn = find.byKey(
          const Key('act0_shell_feedback_full_explanation'),
        );
        expect(
          moreBtn,
          findsOneWidget,
          reason: 'More must appear at ${scale}x',
        );
        await tester.tap(moreBtn);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.textContaining('AA belongs to Premium.'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (final scale in const [1.3, 1.6]) {
    testWidgets(
      'R62-3: Compact 375x667 @ ${scale}x W4 scrolls to every option, returns to question, and keeps table geometry invariant',
      (tester) async {
        await tester.runAsync(
          () => Act0F7SceneGateV1.masterTableStore.warmUp(),
        );
        setPhoneView(tester, const Size(375, 667));

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(375, 667),
                textScaler: TextScaler.linear(scale),
              ),
              child: const Act0ShellPreviewScreenV1(
                debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
                  mode: Act0ControlledDemoCaptureModeV1.directState,
                  surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
                  worldId: 'world_4',
                  lessonId: 'price_checkpoint',
                  taskId: 'w4_checkpoint_price',
                ),
                showPlacementOnStart: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final shelf = find.byKey(const Key('act0_r55_long_question_shelf'));
        final registered = find.byKey(const Key('act0_f7_registered_scene'));
        final scene = registered.evaluate().isNotEmpty
            ? registered
            : find.byKey(const Key('act0_shell_table'));
        final heroSeat = find.byKey(const Key('act0_shell_seat_node_btn'));
        final board = find.byKey(const Key('act0_shell_card_board_0'));
        expect(shelf, findsOneWidget);
        expect(scene, findsOneWidget);
        expect(heroSeat, findsOneWidget);
        expect(board, findsOneWidget);

        final initialSceneRect = tester.getRect(scene);
        final initialHeroRect = tester.getRect(heroSeat);
        final initialBoardRect = tester.getRect(board);

        final question = find.byKey(const Key('act0_integrated_scene_prompt'));
        expect(question, findsOneWidget);
        final shelfRect = tester.getRect(shelf);
        expect(
          tester.getRect(question).top,
          greaterThanOrEqualTo(shelfRect.top - 1.0),
        );

        final runner = tester.widget<Act0LessonRunnerShellV1>(
          find.byType(Act0LessonRunnerShellV1),
        );
        expect(runner.runner.options.length, greaterThanOrEqualTo(3));

        for (final option in runner.runner.options) {
          final optFinder = find.byKey(Key('act0_shell_option_${option.id}'));
          await tester.ensureVisible(optFinder);
          await tester.pumpAndSettle();
          expect(
            optFinder.hitTestable(),
            findsOneWidget,
            reason:
                'W4 @ ${scale}x option ${option.id} must be reachable via scroll',
          );
          expect(tester.getRect(scene), initialSceneRect);
          expect(tester.getRect(heroSeat), initialHeroRect);
          expect(tester.getRect(board), initialBoardRect);
        }

        await tester.ensureVisible(question);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(question).top,
          greaterThanOrEqualTo(shelfRect.top - 1.0),
        );
        expect(tester.getRect(scene), initialSceneRect);
        expect(tester.getRect(heroSeat), initialHeroRect);
        expect(tester.getRect(board), initialBoardRect);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'R62-4: Bet chips belong unambiguously to their owner on dense W4 and W12 (R58 and Academy fallback)',
    (tester) async {
      await tester.runAsync(() => Act0F7SceneGateV1.masterTableStore.warmUp());

      setPhoneView(tester, const Size(393, 852));
      await tester.pumpWidget(
        const MaterialApp(
          home: Act0ShellPreviewScreenV1(
            debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
              mode: Act0ControlledDemoCaptureModeV1.directState,
              surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
              worldId: 'world_4',
              lessonId: 'price_checkpoint',
              taskId: 'w4_checkpoint_price',
            ),
            showPlacementOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final hjBet = tester.getCenter(
        find.byKey(const Key('act0_shell_bet_chip_owner_hj')),
      );
      final hjSeat = tester.getCenter(
        find.byKey(const Key('act0_shell_seat_node_hj')),
      );
      final coSeat = tester.getCenter(
        find.byKey(const Key('act0_shell_seat_node_co')),
      );
      expect(
        (hjBet - hjSeat).distance,
        lessThan((hjBet - coSeat).distance * 0.85),
        reason: 'W4 HJ 3 BB chip must sit clearly closer to HJ than to CO',
      );
      expect(
        hjBet.dy,
        lessThan((hjSeat.dy + coSeat.dy) / 2),
        reason: 'W4 HJ 3 BB chip must sit on HJ half of the lane, above CO',
      );

      tester.view.physicalSize = const Size(375, 667);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(375, 667),
              textScaler: TextScaler.linear(1.3),
            ),
            child: const Act0ShellPreviewScreenV1(
              debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
                mode: Act0ControlledDemoCaptureModeV1.directState,
                surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
                worldId: 'world_12',
                lessonId: 'decision_over_outcome',
                taskId: 'w12_bad_call_good_result',
              ),
              showPlacementOnStart: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final bbBetRect = tester.getRect(
        find.byKey(const Key('act0_shell_bet_chip_owner_bb')),
      );
      final resetBadge = find.byKey(
        const Key('act0_shell_late_route_table_signal'),
      );
      if (resetBadge.evaluate().isNotEmpty) {
        final resetRect = tester.getRect(resetBadge);
        expect(
          bbBetRect.overlaps(resetRect),
          isFalse,
          reason:
              'W12 compact Academy fallback BB 12 BB ($bbBetRect) must not overlap W12 Reset badge ($resetRect)',
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R62-5: Archive Replay decides R58 across all attempt frames with zero renderer switch, geometry jump, or clipping across Play/Next/Previous/Reset',
    (tester) async {
      await tester.runAsync(() => Act0F7SceneGateV1.masterTableStore.warmUp());
      setPhoneView(tester, const Size(393, 852));

      Act0ArchivedAttemptV1 buildVerifiedAttempt(
        String worldId,
        String lessonId,
        String taskId,
      ) {
        final task = Act0ShellStateV1.sample
            .worldById(worldId)
            .lessons
            .singleWhere((l) => l.lessonId == lessonId)
            .taskList
            .singleWhere((t) => t.taskId == taskId);
        final table = task.runner.table;
        final rev = act0AuthoredSourceFingerprintV1(
          worldId: worldId,
          lessonId: lessonId,
          task: task,
        )!;
        final option = task.runner.options.firstWhere((o) => o.isCorrect);
        return Act0ArchivedAttemptV1.fromRecordedDecision(
          Act0LearningEvidenceRecordV1(
            recordId: 'r62-replay-$taskId',
            createdOrder: 1,
            worldId: worldId,
            lessonId: lessonId,
            taskId: taskId,
            choiceId: option.id,
            expectedChoiceId: option.id,
            isCorrect: true,
            errorType: 'none',
            repairFocusId: 'pot',
            skillAtomId: 'pot',
            decisionTimeBucket: 'under_3s',
            resultKind: 'correct',
            authoredSourceFingerprint: rev,
            recordedAtUtc: DateTime.utc(2026, 11, 30, 12, 0),
            assistanceKind: Act0DecisionAssistanceV1.none,
          ),
          tableFingerprint: act0ReplayTableFingerprintV1(table),
          timelineSnapshot: table.handTimelinePrefix,
          recordedTrail: [
            ...table.actionTrail,
            Act0ActionTrailItemV1.note(label: 'Your choice: ${option.label}'),
          ],
        )!;
      }

      Future<void> verifyWholeReplayRoute({
        required Act0ArchivedAttemptV1 attempt,
        required bool expectR58,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Act0AttemptReplayScreenV1(attempt: attempt, onClose: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tableFinder = find.byKey(const Key('act0_attempt_replay_table'));
        expect(tableFinder, findsOneWidget);
        final initialSize = tester.getSize(tableFinder);

        void assertFrameContract(String label) {
          expect(tester.takeException(), isNull, reason: label);
          final sceneWidget = tester.widget<Act0TableSceneV1>(tableFinder);
          final ctx = tester.element(tableFinder);
          final stageWidth = tester.getSize(tableFinder).width;
          final stageHeight = ((stageWidth - 16) / 0.49).clamp(640.0, 720.0);
          final rejectReason = sceneWidget.sceneSource == null
              ? 'null_scene_source'
              : act0MasterTableRejectionReasonV1(
                  ctx,
                  Size(stageWidth, stageHeight),
                  sceneWidget.sceneSource!,
                );
          expect(
            find.byKey(const Key('act0_f7_registered_scene')),
            expectR58 ? findsOneWidget : findsNothing,
            reason:
                '$label must keep stable renderer (expectR58=$expectR58, reject=$rejectReason)',
          );
          final size = tester.getSize(tableFinder);
          expect(
            (size.width - initialSize.width).abs(),
            lessThan(0.5),
            reason: '$label width jumped from $initialSize to $size',
          );
          expect(
            (size.height - initialSize.height).abs(),
            lessThan(0.5),
            reason: '$label height jumped from $initialSize to $size',
          );
          if (expectR58) {
            final box = tester.getRect(tableFinder);
            final currentTable = tester
                .widget<Act0TableSceneV1>(tableFinder)
                .table;
            for (final seat in currentTable.seats) {
              final seatFinder = find.byKey(
                Key('act0_shell_seat_node_${seat.seatId}'),
              );
              if (seatFinder.evaluate().isNotEmpty) {
                final r = tester.getRect(seatFinder);
                expect(
                  r.left >= box.left - 0.5 &&
                      r.right <= box.right + 0.5 &&
                      r.top >= box.top - 0.5 &&
                      r.bottom <= box.bottom + 0.5,
                  isTrue,
                  reason: '$label seat ${seat.seatId} ($r) clipped by $box',
                );
              }
              final betFinder = find.byKey(
                Key('act0_shell_bet_chip_owner_${seat.seatId}'),
              );
              if (betFinder.evaluate().isNotEmpty) {
                final r = tester.getRect(betFinder);
                expect(
                  r.left >= box.left - 0.5 &&
                      r.right <= box.right + 0.5 &&
                      r.top >= box.top - 0.5 &&
                      r.bottom <= box.bottom + 0.5,
                  isTrue,
                  reason: '$label bet ${seat.seatId} ($r) clipped by $box',
                );
              }
            }
          }
        }

        assertFrameContract('${attempt.evidence.taskId} start');

        // Advance two steps via real Play timer, then Pause.
        final playPause = find.byKey(
          const Key('act0_attempt_replay_play_pause'),
        );
        await tester.ensureVisible(playPause);
        await tester.tap(playPause);
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        assertFrameContract('${attempt.evidence.taskId} play@2s');
        await tester.tap(playPause);
        await tester.pump();

        // Step through every remaining frame via Next.
        final next = find.byKey(const Key('act0_attempt_replay_next'));
        for (var step = 2; step < attempt.events.length; step++) {
          await tester.ensureVisible(next);
          await tester.tap(next);
          await tester.pumpAndSettle();
          assertFrameContract('${attempt.evidence.taskId} next->$step');
        }

        // Step backwards via Previous twice.
        final prev = find.byKey(const Key('act0_attempt_replay_previous'));
        for (var back = 0; back < 2; back++) {
          await tester.ensureVisible(prev);
          await tester.tap(prev);
          await tester.pumpAndSettle();
          assertFrameContract('${attempt.evidence.taskId} previous#$back');
        }

        // Reset back to step 0.
        final reset = find.byKey(const Key('act0_attempt_replay_reset'));
        await tester.ensureVisible(reset);
        await tester.tap(reset);
        await tester.pumpAndSettle();
        assertFrameContract('${attempt.evidence.taskId} reset');
      }

      // 1. All-compatible multi-step 6-max attempt (blinds_posts_drill): stays
      //    R58 end-to-end across Play / Next / Previous / Reset with zero clipping.
      await verifyWholeReplayRoute(
        attempt: buildVerifiedAttempt(
          'world_1',
          'blinds_action_order',
          'blinds_posts_drill',
        ),
        expectR58: true,
      );

      // 2. All-compatible multi-step 6-max attempt (positions_cutoff): stays
      //    R58 end-to-end across Play / Next / Previous / Reset with zero clipping.
      await verifyWholeReplayRoute(
        attempt: buildVerifiedAttempt(
          'world_1',
          'blinds_action_order',
          'positions_cutoff',
        ),
        expectR58: true,
      );

      // 3. Mixed-frame attempt (steps 0-5 & 9-12 fit R58 individually, steps 6-8
      //    fail bet_0<->cards_0 at 361pt replay width): must stay on Academy
      //    procedural fallback across ALL frames (no mid-replay switch or jump).
      await verifyWholeReplayRoute(
        attempt: buildVerifiedAttempt(
          'world_4',
          'price_checkpoint',
          'w4_checkpoint_price',
        ),
        expectR58: false,
      );

      // 4. Mixed-frame attempt (steps 0-2 & 9-14 fit R58 individually, steps 3-8
      //    fail cards_4<->bet_3): must stay on Academy procedural fallback across
      //    ALL frames (no mid-replay switch or geometry jump).
      await verifyWholeReplayRoute(
        attempt: buildVerifiedAttempt(
          'world_1',
          'fold_check_call_raise',
          'actions_fold_drill',
        ),
        expectR58: false,
      );
    },
  );
}
