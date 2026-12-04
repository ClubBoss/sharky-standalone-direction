import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

// Accessibility regression: the seat's visual labels are still drawn but
// do not repeat its spoken summary or pre-announce the correct answer.
const _cases = [
  'positions_late_seat',
  'w8_effective_stack_seat',
  'w4_price_find_bettor',
];

void main() {
  for (final id in _cases) {
    testWidgets(
      'seat summary stays truthful before and after an incorrect choice: $id',
      (tester) async {
        final row = [
          for (final world in Act0ShellStateV1.sample.worlds)
            for (final lesson in world.lessons)
              for (final task in lesson.taskList)
                if (task.taskId == id)
                  (world: world, lesson: lesson, task: task),
        ].single;
        final task = row.task;
        final wrong = task.runner.options.firstWhere((o) => !o.isCorrect);
        final assistance = <Act0DecisionAssistanceV1>[];
        final decisions = <Act0CompletedDecisionV1>[];
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        Future<void> mount(Act0LessonPhaseV1 phase, {String? selected}) =>
            tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Act0LessonRunnerShellV1(
                    runner: task.runner.copyWith(
                      phase: phase,
                      selectedOptionId: selected,
                      teachingStepIndex: task.runner.teachingSteps.length,
                    ),
                    worldNumber: row.world.worldNumber,
                    selectedWorldId: row.world.worldId,
                    selectedLessonId: row.lesson.lessonId,
                    selectedTaskId: task.taskId,
                    selectedTaskTitle: task.title,
                    selectedTaskFamily: task.resolvedTaskFamily,
                    compositionFamily: task.resolvedCompositionFamily,
                    tablePresentation: task.tablePresentation,
                    onBack: () {},
                    onContinueTheory: () {},
                    onChooseOption: (_) {},
                    onCompletedDecision: decisions.add,
                    onContinueReview: () {},
                    onChoiceAssistance: assistance.add,
                  ),
                ),
              ),
            );
        await mount(task.entryPhase);
        final handle = tester.ensureSemantics();
        await tester.pumpAndSettle();
        List<String> spoken() {
          final labels = <String>[];
          void inspect(SemanticsNode n) {
            if (n.label.isNotEmpty || n.value.isNotEmpty)
              labels.add('${n.label} / ${n.value}');
            n.visitChildren((child) {
              inspect(child);
              return true;
            });
          }

          inspect(
            tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!,
          );
          return labels;
        }

        final tap = find.byKey(Key('act0_shell_seat_tap_${wrong.seatId}'));
        final before = spoken();
        final button = find.byKey(
          Key('act0_shell_seat_button_${wrong.seatId}'),
        );
        final canTap = tester
            .getSemantics(button)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap);
        await tester.ensureVisible(tap);
        await tester.tap(tap);
        await tester.pumpAndSettle();
        await mount(Act0LessonPhaseV1.review, selected: wrong.id);
        await tester.pumpAndSettle();
        final after = spoken();
        handle.dispose();
        expect(canTap, isTrue);
        expect(decisions.single.selectedId, wrong.id);
        expect(decisions.single.isCorrect, isFalse);
        expect(before.join(' '), isNot(contains('seat to find')));
        final selectable = before
            .where(
              (line) =>
                  line.contains('Select ') && line.contains('can be chosen'),
            )
            .toList();
        expect(selectable, isNotEmpty);
        for (final line in selectable) {
          expect(line, isNot(matches(RegExp(r'Select (\w+) / \1\b'))));
        }
        if (id == 'w8_effective_stack_seat') {
          final btn = before.where((line) => line.startsWith('BTN, stack'));
          expect(btn, hasLength(1));
          expect(btn.single, 'BTN, stack 100 BB, dealer button, folded / ');
        }
        expect(after.join(' '), contains('incorrect choice'));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
