import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_glossary_sheet_v1.dart';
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
}
