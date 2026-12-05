import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One authored bet-sizing scene (w4_value_bet) through the real lesson
/// screen at 1.3x text: on the beat where the opponent is to act, the exact
/// stack text and the visible "To act" tag are both on screen and their
/// bounds do not overlap. Flutter layout only; no Simulator.
void main() {
  const sceneId = 'w4_value_bet';
  final sizes = [
    ('393', const Size(393, 852)),
    ('430', const Size(430, 932)),
    ('375', const Size(375, 812)),
  ];
  for (final (label, size) in sizes) {
    testWidgets('To act tag and exact stack at $label x1.3', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final s = [
        for (final w in Act0ShellStateV1.authoredCatalog.worlds)
          for (final l in w.lessons)
            for (final k in l.taskList)
              if (k.taskId == sceneId) (w: w, l: l, k: k),
      ].single;
      final runner = normalizeAct0SeatTapRunnerV1(s.k.runner);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: Act0ShellPreviewScreenV1(
            initialPhase: Act0LessonPhaseV1.drill,
            showPlacementOnStart: false,
            debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
              mode: Act0ControlledDemoCaptureModeV1.directState,
              surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
              worldId: s.w.worldId,
              lessonId: s.l.lessonId,
              taskId: sceneId,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final plan = act0TableChoreographyPlanForTableV1(runner.table);
      final beats = plan?.beats.length ?? 0;
      final screen = Offset.zero & size;
      var together = 0;
      for (var beat = 0; beat <= beats + 2; beat++) {
        await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 500));
        for (final seat in runner.table.seats) {
          final tag = find.byKey(
            Key('act0_shell_seat_turn_tag_${seat.seatId}'),
          );
          if (tag.evaluate().isEmpty) continue;
          final stack = (seat.stackLabel ?? '').trim();
          final text = find.descendant(
            of: find.byKey(Key('act0_shell_seat_node_${seat.seatId}')),
            matching: find.text(stack),
          );
          expect(stack, isNotEmpty);
          expect(text, findsOneWidget, reason: 'exact $stack on beat $beat');
          final tagRect = tester.getRect(tag);
          final textRect = tester.getRect(text);
          expect(tagRect.width, greaterThan(10), reason: 'tag has size');
          expect(screen.contains(tagRect.topLeft), isTrue);
          expect(screen.contains(tagRect.bottomRight), isTrue);
          final i = tagRect.intersect(textRect);
          expect(
            i.width > 0.5 && i.height > 0.5,
            isFalse,
            reason: 'tag $tagRect overlaps $stack $textRect on beat $beat',
          );
          together++;
        }
      }
      expect(together, greaterThan(0), reason: 'tag and stack were both seen');
    });
  }
}
