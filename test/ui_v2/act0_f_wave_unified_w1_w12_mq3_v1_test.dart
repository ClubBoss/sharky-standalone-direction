import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// Wave F Packet 4 test harness:
/// - W1–W12 authored scenario inventory check
/// - Representative W1, W4, W8, and W12 graded decision mount + unconditional
///   tap & grade-callback verification
/// - Seeded runner assistance + grade-callback firing order check (widget-level
///   contract check only; does NOT prove persisted cold resume or replace
///   production W1/J1 M-Q3.FIRST-DECISION timing).
///
/// Boundary note: Physical V9, real-iPhone performance, M-Q3.FIRST-DECISION
/// field/E2E timing, novice human verification, signing, and TestFlight remain
/// open/deferred.

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _answerControlFinder(Act0RunnerOptionV1 option) {
  final optionButton = find.byKey(Key('act0_shell_option_${option.id}'));
  if (optionButton.evaluate().isNotEmpty) {
    return optionButton;
  }
  final seatTarget = find.byKey(
    Key('act0_table_seat_target_${option.id.toLowerCase()}'),
  );
  if (seatTarget.evaluate().isNotEmpty) {
    return seatTarget;
  }
  return optionButton;
}

void main() {
  test('W1–W12 authored scenario inventory: every world exposes lessons and '
      'graded decision tasks with valid options', () {
    for (var worldNumber = 1; worldNumber <= 12; worldNumber++) {
      final worldId = 'world_$worldNumber';
      final world = Act0ShellStateV1.sample.worldById(worldId);
      expect(world.lessons, isNotEmpty, reason: '$worldId has lessons');
      final gradedTasks = world.lessons
          .expand((lesson) => lesson.taskList)
          .where(
            (task) =>
                task.runner.options.isNotEmpty &&
                task.runner.options.any((option) => option.isCorrect),
          )
          .toList(growable: false);
      expect(
        gradedTasks,
        isNotEmpty,
        reason: '$worldId must have at least one graded decision task',
      );
    }
  });

  for (final worldNumber in const [1, 4, 8, 12]) {
    testWidgets(
      'W$worldNumber representative graded decision mounts cleanly at 393x852, '
      'exposes a hittable answer control, and fires onCompletedDecision',
      (tester) async {
        const size = Size(393, 852);
        _setView(tester, size);
        final worldId = 'world_$worldNumber';
        final world = Act0ShellStateV1.sample.worldById(worldId);
        Act0LessonCardV1? lesson;
        Act0LessonTaskV1? task;
        // Prefer standard CTA-option decision tasks (non-seat-tap, non-explicit
        // number entry) so every representative world exercises a real option
        // tap and graded callback without skipping.
        for (final candidateLesson in world.lessons) {
          for (final candidateTask in candidateLesson.taskList) {
            final runner = candidateTask.runner;
            final hasSeatTargets = runner.options.any(
              (option) => option.seatId != null,
            );
            if (!runner.hideTable &&
                !hasSeatTargets &&
                runner.options.length >= 2 &&
                runner.options.any((option) => option.isCorrect)) {
              lesson = candidateLesson;
              task = candidateTask;
              break;
            }
          }
          if (task != null) break;
        }
        expect(
          task,
          isNotNull,
          reason: '$worldId must have a representative CTA graded decision',
        );

        Act0CompletedDecisionV1? graded;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(size: size),
              child: Scaffold(
                body: Act0LessonRunnerShellV1(
                  runner: task!.runner.copyWith(
                    phase: Act0LessonPhaseV1.drill,
                    teachingStepIndex: task.runner.teachingSteps.length,
                  ),
                  worldNumber: worldNumber,
                  selectedWorldId: worldId,
                  selectedLessonId: lesson!.lessonId,
                  selectedTaskId: task.taskId,
                  selectedTaskTitle: task.title,
                  selectedTaskFamily: task.resolvedTaskFamily,
                  compositionFamily: task.resolvedCompositionFamily,
                  tablePresentation: task.tablePresentation,
                  progressLabel: 'Step 1 of 5',
                  onBack: () {},
                  onContinueTheory: () {},
                  onContinueReview: () {},
                  onChooseOption: (_) {},
                  onCompletedDecision: (decision) => graded = decision,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();

        final correct = task.runner.options.firstWhere((o) => o.isCorrect);
        final answerFinder = _answerControlFinder(correct);
        expect(
          answerFinder,
          findsOneWidget,
          reason: '$worldId (${task.taskId}) must expose the answer control',
        );
        await tester.ensureVisible(answerFinder);
        await tester.pumpAndSettle();
        expect(
          answerFinder.hitTestable(),
          findsOneWidget,
          reason: '$worldId (${task.taskId}) answer control must be hittable',
        );
        await tester.tap(answerFinder);
        await tester.pumpAndSettle();

        expect(
          graded,
          isNotNull,
          reason: '$worldId (${task.taskId}) must fire onCompletedDecision',
        );
        expect(graded!.isCorrect, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Seeded runner grade-callback coverage: onCompletedDecision does not fire '
    'on mount and propagates seeded quickHint assistance upon answer tap',
    (tester) async {
      const size = Size(393, 852);
      _setView(tester, size);
      final world = Act0ShellStateV1.sample.worldById('world_4');
      final lesson = world.lessons.firstWhere(
        (l) => l.taskList.any((t) => t.taskId == 'w4_value_purpose'),
      );
      final task = lesson.taskList.firstWhere(
        (t) => t.taskId == 'w4_value_purpose',
      );
      final recallStep = lesson.taskList
          .firstWhere((t) => t.taskId == 'w4_purpose_intro')
          .runner
          .teachingSteps
          .first;

      var callbackCount = 0;
      Act0CompletedDecisionV1? recorded;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: size),
            child: Scaffold(
              body: Act0LessonRunnerShellV1(
                runner: task.runner.copyWith(
                  phase: Act0LessonPhaseV1.drill,
                  teachingStepIndex: task.runner.teachingSteps.length,
                ),
                worldNumber: 4,
                selectedWorldId: 'world_4',
                selectedLessonId: lesson.lessonId,
                selectedTaskId: task.taskId,
                selectedTaskTitle: task.title,
                selectedTaskFamily: task.resolvedTaskFamily,
                compositionFamily: task.resolvedCompositionFamily,
                tablePresentation: task.tablePresentation,
                theoryRecallStep: recallStep,
                progressLabel: 'Step 2 of 5',
                initialChoiceAssistance: Act0DecisionAssistanceV1.quickHint,
                isAssistedDecision: true,
                onBack: () {},
                onContinueTheory: () {},
                onContinueReview: () {},
                onChooseOption: (_) {},
                onCompletedDecision: (decision) {
                  callbackCount += 1;
                  recorded = decision;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      // Screen mount alone must never emit a graded completion callback.
      expect(callbackCount, 0);
      expect(recorded, isNull);

      final correct = task.runner.options.firstWhere((o) => o.isCorrect);
      final choice = find.byKey(Key('act0_shell_option_${correct.id}'));
      expect(choice, findsOneWidget);
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      expect(choice.hitTestable(), findsOneWidget);
      await tester.tap(choice);
      await tester.pumpAndSettle();

      // Callback fires once on tap and carries the seeded assistance kind.
      expect(callbackCount, 1);
      expect(recorded, isNotNull);
      expect(recorded!.isCorrect, isTrue);
      expect(recorded!.assistanceKind, Act0DecisionAssistanceV1.quickHint);
      expect(tester.takeException(), isNull);
    },
  );
}
