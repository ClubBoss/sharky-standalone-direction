import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_scene_v3.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

void main() {
  testWidgets(
    'LESSON-01.FORMATS: resettable scroll preserves offset on normal redraw and resets on new page/task',
    (tester) async {
      final identity = ValueNotifier<String>('task_1|0');
      final redraw = ValueNotifier<int>(0);
      addTearDown(identity.dispose);
      addTearDown(redraw.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 120,
              child: ValueListenableBuilder<String>(
                valueListenable: identity,
                builder: (_, currentId, _) => ValueListenableBuilder<int>(
                  valueListenable: redraw,
                  builder: (_, tick, _) =>
                      Act0ResettableSingleChildScrollViewV1(
                        scrollKey: const Key('test_resettable_scroll'),
                        resetIdentity: currentId,
                        child: Column(
                          children: [
                            for (var i = 0; i < 12; i++)
                              SizedBox(
                                height: 40,
                                child: Text('Line $i tick=$tick id=$currentId'),
                              ),
                          ],
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
      );

      final scrollFinder = find.byKey(const Key('test_resettable_scroll'));
      ScrollPosition position() => tester
          .state<ScrollableState>(
            find.descendant(
              of: scrollFinder,
              matching: find.byType(Scrollable),
            ),
          )
          .position;

      expect(position().pixels, 0.0);
      await tester.drag(scrollFinder, const Offset(0, -140));
      await tester.pumpAndSettle();
      final scrolledOffset = position().pixels;
      expect(scrolledOffset, greaterThan(40.0));

      // Ordinary redraw with same task/page identity must NOT reset scroll.
      redraw.value += 1;
      await tester.pumpAndSettle();
      expect(position().pixels, closeTo(scrolledOffset, 0.01));

      // Advancing to a new task/page identity MUST reset scroll to top (0.0).
      identity.value = 'task_2|0';
      await tester.pumpAndSettle();
      expect(position().pixels, 0.0);
    },
  );

  testWidgets(
    'SYS-05.TOUCH-TARGETS & TABLE-08.HINT: theory nav, hint trigger, full explanation, and large-text hint reveal',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final w4Lesson = Act0ShellStateV1.sample
          .worldById('world_4')
          .lessons
          .firstWhere((lesson) => lesson.lessonId == 'why_bets_happen');
      final valueTask = w4Lesson.taskList.firstWhere(
        (task) => task.taskId == 'w4_value_purpose',
      );
      final introTask = w4Lesson.taskList.firstWhere(
        (task) => task.taskId == 'w4_purpose_intro',
      );

      // 1. Multi-page theory Back button touch target >= 44x44 pt.
      final teachingRunner = valueTask.runner.copyWith(
        phase: Act0LessonPhaseV1.drill,
        teachingStepIndex: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              body: Act0LessonRunnerShellV1(
                runner: teachingRunner,
                worldNumber: 4,
                selectedWorldId: 'world_4',
                selectedLessonId: 'why_bets_happen',
                selectedTaskId: valueTask.taskId,
                onBack: () {},
                onPreviousTheory: () {},
                onContinueTheory: () {},
                onContinueReview: () {},
                onChooseOption: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      final nextPage = find.byKey(const Key('act0_shell_continue_cta'));
      expect(nextPage, findsOneWidget);
      await tester.tap(nextPage);
      await tester.pumpAndSettle();
      final prevTheory = find.byKey(const Key('act0_shell_previous_cta'));
      expect(prevTheory, findsOneWidget);
      final prevSize = tester.getSize(prevTheory);
      expect(prevSize.width, greaterThanOrEqualTo(44.0));
      expect(prevSize.height, greaterThanOrEqualTo(44.0));

      // 2. Decision under Large Text (1.35x): Need a hint? >= 44pt & tapping it
      // immediately reveals Quick hint + Back to choices inside the viewport.
      final decisionRunner = valueTask.runner.copyWith(
        phase: Act0LessonPhaseV1.drill,
        teachingStepIndex: valueTask.runner.teachingSteps.length,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              body: Act0LessonRunnerShellV1(
                runner: decisionRunner,
                worldNumber: 4,
                selectedWorldId: 'world_4',
                selectedLessonId: 'why_bets_happen',
                selectedTaskId: valueTask.taskId,
                theoryRecallStep: introTask.runner.teachingSteps.first,
                onBack: () {},
                onContinueTheory: () {},
                onContinueReview: () {},
                onChooseOption: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));

      final hintBtn = find.byKey(const Key('act0_shell_theory_recall_cta'));
      expect(hintBtn, findsOneWidget);
      final hintSize = tester.getSize(hintBtn);
      expect(hintSize.width, greaterThanOrEqualTo(44.0));
      expect(hintSize.height, greaterThanOrEqualTo(44.0));

      await tester.ensureVisible(hintBtn);
      await tester.pumpAndSettle();
      await tester.tap(hintBtn);
      await tester.pumpAndSettle();

      final backToChoices = find.byKey(
        const Key('act0_shell_theory_recall_close_cta'),
      );
      expect(backToChoices.hitTestable(), findsOneWidget);
      final backRect = tester.getRect(backToChoices);
      expect(backRect.top, greaterThanOrEqualTo(0));
      expect(backRect.bottom, lessThanOrEqualTo(852));

      // 3. Wrong feedback under Large Text (1.35x): Full explanation button >= 44x44 pt.
      final wrongOption = valueTask.runner.options.firstWhere(
        (option) => !option.isCorrect,
      );
      final wrongRunner = decisionRunner.copyWith(
        phase: Act0LessonPhaseV1.review,
        selectedOptionId: wrongOption.id,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              textScaler: TextScaler.linear(1.35),
            ),
            child: Scaffold(
              body: Act0LessonRunnerShellV1(
                runner: wrongRunner,
                worldNumber: 4,
                selectedWorldId: 'world_4',
                selectedLessonId: 'why_bets_happen',
                selectedTaskId: valueTask.taskId,
                onBack: () {},
                onContinueTheory: () {},
                onContinueReview: () {},
                onChooseOption: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fullExp = find.byKey(
        const Key('act0_shell_feedback_full_explanation'),
      );
      expect(fullExp, findsOneWidget);
      final fullExpSize = tester.getSize(fullExp);
      expect(fullExpSize.width, greaterThanOrEqualTo(44.0));
      expect(fullExpSize.height, greaterThanOrEqualTo(44.0));
      expect(tester.takeException(), isNull);
    },
  );
}
