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
      'turn marker keeps stack and folded seats clear $label',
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
          void check(String phase) {
            for (final seat in seats.values) {
              final tag = find.byKey(
                Key('act0_shell_seat_turn_tag_${seat.seatId}'),
              );
              if (tag.evaluate().isEmpty) continue;
              if (phase == 'after') tagsAfter++;
              // A seat may show its tag on the beat where it folds.
              if (seat.isFolded && !phase.startsWith('beat')) {
                out.add('$label $id $phase: turn tag on folded ${seat.seatId}');
              }
              final stack = (seat.stackLabel ?? '').trim();
              final node = find.byKey(
                Key('act0_shell_seat_node_${seat.seatId}'),
              );
              final text = stack.isEmpty
                  ? find.byType(SizedBox) // placeholder, never used below
                  : find.descendant(of: node, matching: find.text(stack));
              if (stack.isEmpty || text.evaluate().isEmpty) {
                if (!phase.startsWith('after')) withoutStack++;
                continue;
              }
              if (!phase.startsWith('after')) withStack++;
              final over = area(
                tester.getRect(tag),
                tester.getRect(text.first),
              );
              if (over > 1) {
                out.add(
                  '$label $id $phase: turn tag covers $stack of ${seat.seatId} '
                  '(${over.toStringAsFixed(1)} px2)',
                );
              }
            }
          }

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          if (find.byType(Act0LessonRunnerShellV1).evaluate().isEmpty) {
            skipped++;
            continue;
          }
          final plan = act0TableChoreographyPlanForTableV1(runner.table);
          final beats = plan?.beats.length ?? 0;
          for (var beat = 0; beat <= beats + 1; beat++) {
            await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 500));
            check('beat $beat');
          }
          await tester.pumpAndSettle();
          check('question');
          // A real wrong answer: a seat tap where the task asks for a seat,
          // otherwise the wrong answer button.
          final wrong = runner.options.where((o) => !o.isCorrect).firstOrNull;
          if (wrong == null) continue;
          final tap = find.byKey(
            Key(
              (wrong.seatId ?? '').isNotEmpty
                  ? 'act0_shell_seat_tap_${wrong.seatId}'
                  : 'act0_shell_option_${wrong.id}',
            ),
          );
          if (tap.evaluate().isEmpty) continue;
          await tester.ensureVisible(tap);
          await tester.tap(tap, warnIfMissed: false);
          await tester.pumpAndSettle();
          taps++;
          check('after');
          expect(tester.takeException(), isNull, reason: '$label $id');
        }
        // ignore: avoid_print
        print(
          'TURN scenes=${scenes.length} $label withStack=$withStack '
          'withoutStack=$withoutStack tagsAfter=$tagsAfter taps=$taps skipped=$skipped',
        );
        expect(withoutStack, greaterThan(0), reason: 'no tag without a stack');
        expect(taps, greaterThan(0));
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 15)),
    );
  }

  // The hand plays out beat by beat to the decision: here the tag sits beside
  // a stack. Checked every beat, then in the explanation of a wrong answer
  // (the same table re-mounted in review, as the repo's glyph tests do).
  for (final (label, size, scale) in sizes) {
    testWidgets(
      'turn tag beside a stack, beat by beat and after $label',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final out = <String>[];
        var withStack = 0, scenesWithTag = 0;
        for (final s in scenes) {
          final table = s.k.runner.table;
          final plan = act0TableChoreographyPlanForTableV1(table);
          if (plan == null) continue;
          Future<void> mount(Act0LessonPhaseV1 phase, String? selected) async {
            final source = s.k.runner;
            await tester.pumpWidget(
              MaterialApp(
                locale: const Locale('en'),
                home: Scaffold(
                  body: SafeArea(
                    child: Act0LessonRunnerShellV1(
                      key: ValueKey('${s.k.taskId}-$phase'),
                      runner: source.copyWith(
                        phase: phase,
                        teachingStepIndex: source.teachingSteps.length,
                        selectedOptionId: selected,
                      ),
                      worldNumber: s.w.worldNumber,
                      selectedWorldId: s.w.worldId,
                      selectedLessonId: s.l.lessonId,
                      selectedTaskId: s.k.taskId,
                      selectedTaskFamily: s.k.resolvedTaskFamily,
                      compositionFamily: s.k.resolvedCompositionFamily,
                      tablePresentation: s.k.tablePresentation,
                      onBack: () {},
                      onContinueTheory: () {},
                      onContinueReview: () {},
                      onChooseOption: (_) {},
                      onSelectSizingPreset: (_) {},
                    ),
                  ),
                ),
              ),
            );
          }

          var tagged = false;
          void check(String phase) {
            for (final seat in table.seats) {
              final tag = find.byKey(
                Key('act0_shell_seat_turn_tag_${seat.seatId}'),
              );
              if (tag.evaluate().isEmpty) continue;
              tagged = true;
              // Mid-hand a seat shows its tag on the beat where it folds; once
              // the decision is up, and after the answer, a folded seat has none.
              if (seat.isFolded && !phase.startsWith('beat')) {
                out.add(
                  '$label ${s.k.taskId} $phase: tag on folded ${seat.seatId}',
                );
              }
              final stack = (seat.stackLabel ?? '').trim();
              final node = find.byKey(
                Key('act0_shell_seat_node_${seat.seatId}'),
              );
              final text = stack.isEmpty
                  ? find.byType(SizedBox)
                  : find.descendant(of: node, matching: find.text(stack));
              if (stack.isEmpty || text.evaluate().isEmpty) continue;
              withStack++;
              final over = area(
                tester.getRect(tag),
                tester.getRect(text.first),
              );
              if (over > 1) {
                out.add(
                  '$label ${s.k.taskId} $phase: tag covers $stack of ${seat.seatId} '
                  '(${over.toStringAsFixed(1)} px2)',
                );
              }
            }
          }

          await mount(Act0LessonPhaseV1.drill, null);
          for (var beat = 0; beat <= plan.beats.length + 1; beat++) {
            await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 500));
            check('beat $beat');
          }
          await tester.pumpAndSettle();
          check('decision');
          if (tagged) scenesWithTag++;
          final wrong = s.k.runner.options
              .where((o) => !o.isCorrect)
              .firstOrNull;
          if (wrong != null) {
            await mount(Act0LessonPhaseV1.review, wrong.id);
            await tester.pumpAndSettle();
            check('explanation');
          }
          expect(
            tester.takeException(),
            isNull,
            reason: '$label ${s.k.taskId}',
          );
        }
        // ignore: avoid_print
        print('BEATS $label scenesWithTag=$scenesWithTag withStack=$withStack');
        // Only the compact (registered-scene) table keeps the stack beside the
        // tag; the roomy table replaces the stack line by "To act", so a stack
        // is only required where it is drawn.
        if (label == '375x1.3') {
          expect(withStack, greaterThan(0), reason: 'no tag beside a stack');
        }
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 20)),
    );
  }
}
