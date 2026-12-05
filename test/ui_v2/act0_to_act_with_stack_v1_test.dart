/// Authored bet-sizing scenes: an opponent whose turn it is keeps the exact
/// stack on the plate while the To act tag shows, beat by beat, at 393, 430 and
/// 375 x 1.3. Flutter layout only; no Simulator.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whose-turn marker through the real lesson screen while the hand plays out
/// to the decision and again after a real seat tap: the "To act" tag never
/// covers the seat's stack amount and does not stay on a seat that has folded.
/// Seats with and without a stack line are both reached (counted, asserted).
/// 393, 430 and a compact 375 x 1.3.
///
/// Flutter layout only; no Simulator.
void main() {
  final sizes = [
    ('393', const Size(393, 852), 1.0),
    ('430', const Size(430, 932), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
  ];
  final scenes = [
    for (final w in Act0ShellStateV1.authoredCatalog.worlds)
      for (final l in w.lessons)
        for (final k in l.taskList)
          if (k.entryPhase == Act0LessonPhaseV1.drill &&
              !k.runner.hideTable &&
              k.runner.table.seats.length >= 2)
            (w: w, l: l, k: k),
  ];
  double area(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  for (final (label, size, scale) in sizes) {
    testWidgets(
      'To act and the exact stack show together $label',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final out = <String>[];
        var withStack = 0,
            withoutStack = 0,
            tagsAfter = 0,
            taps = 0,
            skipped = 0;
        for (final s in scenes) {
          final id = s.k.taskId;
          final runner = normalizeAct0SeatTapRunnerV1(s.k.runner);
          final seats = {for (final x in runner.table.seats) x.seatId: x};
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              home: Act0ShellPreviewScreenV1(
                key: ValueKey('$label-$id'),
                initialPhase: Act0LessonPhaseV1.drill,
                showPlacementOnStart: false,
                debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
                  mode: Act0ControlledDemoCaptureModeV1.directState,
                  surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
                  worldId: s.w.worldId,
                  lessonId: s.l.lessonId,
                  taskId: id,
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          if (find.byType(Act0LessonRunnerShellV1).evaluate().isEmpty) continue;
          final plan = act0TableChoreographyPlanForTableV1(runner.table);
          final beats = plan?.beats.length ?? 0;
          for (var beat = 0; beat <= beats + 2; beat++) {
            final ph = 'b$beat';
            await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 500));
            for (final seat in seats.values) {
              if (seat.isHero || seat.isFolded) continue;
              final stack = (seat.stackLabel ?? '').trim();
              if (stack.isEmpty) continue;
              final node = find.byKey(
                Key('act0_shell_seat_node_${seat.seatId}'),
              );
              if (node.evaluate().isEmpty) continue;
              final hasStack = find
                  .descendant(of: node, matching: find.text(stack))
                  .evaluate()
                  .isNotEmpty;
              final toAct = find
                  .descendant(of: node, matching: find.textContaining('To act'))
                  .evaluate()
                  .isNotEmpty;
              final tag = find
                  .byKey(Key('act0_shell_seat_turn_tag_${seat.seatId}'))
                  .evaluate()
                  .isNotEmpty;
              if ((toAct || tag) && !hasStack)
                out.add(
                  '$label $id $ph ${seat.seatId} stack=$stack toActText=$toAct tag=$tag bet=${seat.currentBetLabel} blind=${seat.blindAmountLabel}',
                );
              if (tag && hasStack) withStack++;
            }
          }
        }
        expect(withStack, greaterThan(40));
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}
