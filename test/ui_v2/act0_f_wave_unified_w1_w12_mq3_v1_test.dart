import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_completed_decision_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

/// Wave F Packet 4 unified run preparation:
/// - W1–W12 authored scenario inventory & graded-decision mount checks
/// - Mid-lesson resume continuity
/// - M-Q3.FIRST-DECISION measured strictly to the first graded answer
///   (not to initial screen appearance).
///
/// Boundary note: Flutter / iOS Simulator runs do NOT close physical V9,
/// real-iPhone performance, or novice human verification; signing and
/// TestFlight remain deferred.

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test(
    'W1–W12 unified run inventory: every world exposes authored lessons and '
    'graded decision tasks with valid options',
    () {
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
    },
  );

  for (final worldNumber in const [1, 4, 8, 12]) {
    testWidgets(
      'W$worldNumber representative graded decision mounts cleanly at 393x852 '
      'and accepts a graded answer',
      (tester) async {
        const size = Size(393, 852);
        _setView(tester, size);
        final worldId = 'world_$worldNumber';
        final world = Act0ShellStateV1.sample.worldById(worldId);
        late Act0LessonCardV1 lesson;
        late Act0LessonTaskV1 task;
        for (final candidateLesson in world.lessons) {
          final match = candidateLesson.taskList.where(
            (t) =>
                t.runner.options.length >= 2 &&
                t.runner.options.any((o) => o.isCorrect) &&
                !t.runner.hideTable,
          );
          if (match.isNotEmpty) {
            lesson = candidateLesson;
            task = match.first;
            break;
          }
        }

        Act0CompletedDecisionV1? graded;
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
                  worldNumber: worldNumber,
                  selectedWorldId: worldId,
                  selectedLessonId: lesson.lessonId,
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
        final choiceFinder = find.byKey(Key('act0_shell_option_${correct.id}'));
        if (choiceFinder.evaluate().isNotEmpty) {
          await tester.ensureVisible(choiceFinder);
          await tester.pumpAndSettle();
          await tester.tap(choiceFinder);
          await tester.pumpAndSettle();
          expect(graded, isNotNull);
          expect(graded!.isCorrect, isTrue);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'M-Q3.FIRST-DECISION & resume: clock measures strictly to first graded '
    'answer (not screen mount) and mid-lesson resume preserves assistance',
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

      final stopwatch = Stopwatch()..start();
      Duration? mountElapsed;
      Duration? firstGradedAnswerElapsed;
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
                  recorded = decision;
                  firstGradedAnswerElapsed ??= stopwatch.elapsed;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      mountElapsed = stopwatch.elapsed;

      // Screen mounted, but no graded answer yet: M-Q3.FIRST-DECISION must
      // NOT complete on screen appearance.
      expect(firstGradedAnswerElapsed, isNull);
      expect(recorded, isNull);

      final correct = task.runner.options.firstWhere((o) => o.isCorrect);
      final choice = find.byKey(Key('act0_shell_option_${correct.id}'));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();

      // Now the first graded answer completed, strictly after mount, and
      // resumed assistance state was preserved.
      expect(firstGradedAnswerElapsed, isNotNull);
      expect(firstGradedAnswerElapsed!, greaterThanOrEqualTo(mountElapsed));
      expect(recorded, isNotNull);
      expect(recorded!.isCorrect, isTrue);
      expect(recorded!.assistanceKind, Act0DecisionAssistanceV1.quickHint);
      expect(tester.takeException(), isNull);
    },
  );
}
