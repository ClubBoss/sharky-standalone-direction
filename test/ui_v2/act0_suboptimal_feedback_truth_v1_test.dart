import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_scene_v3.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_sharky_coach_phrase_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('F01 follow-up: unsure is coaching, never a correct read', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final task = Act0ShellStateV1.sample
        .worldById('world_1')
        .lessons
        .firstWhere((lesson) => lesson.lessonId == 'first_table_guide')
        .taskList
        .firstWhere(
          (entry) => entry.taskId == 'what_poker_is_table_read_transfer',
        );
    final check = placementQuickCheckRunnerV1(
      task.runner.copyWith(
        phase: Act0LessonPhaseV1.drill,
        teachingSteps: const <Act0TeachingStepV1>[],
      ),
      signalId: 'board_private_cards',
      checkIndex: 2,
      checkCount: 3,
    );
    expect(
      check.options.firstWhere((option) => option.id == 'not_sure_yet').quality,
      Act0FeedbackQualityV1.suboptimal,
    );

    Future<Act0LearningSceneGuideV3> renderReview(String selectedId) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Act0LessonRunnerShellV1(
              runner: check.copyWith(
                phase: Act0LessonPhaseV1.review,
                selectedOptionId: selectedId,
                primaryCtaLabel: 'Next check',
              ),
              selectedTaskFamily: task.resolvedTaskFamily,
              tableVisualVariant: Act0ShellTableVisualVariantV1.refinedDev2,
              onBack: () {},
              onContinueTheory: () {},
              onChooseOption: (_) {},
              onContinueReview: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return tester.widget<Act0LearningSceneGuideV3>(
        find.byType(Act0LearningSceneGuideV3),
      );
    }

    final unsure = await renderReview('not_sure_yet');
    expect(unsure.phase.name, 'feedbackSuboptimal');
    expect(unsure.eyebrow, 'LET\'S CHECK THE CLUE');
    expect(unsure.headline, 'Not sure yet? Let\'s check the table clue.');
    expect(unsure.support, isNotEmpty);
    expect(unsure.sharkyState, Act0SharkyCompanionStateV1.neutral);
    expect(unsure.eyebrow, isNot('CORRECT READ'));
    expect(unsure.headline, isNot(contains('was right')));
    expect(unsure.eyebrow, isNot('MISSED CLUE'));

    final correct = await renderReview('board_cards');
    expect(correct.phase.name, 'feedbackCorrect');
    expect(correct.eyebrow, 'CORRECT READ');
    expect(correct.headline, 'Right answer: Board cards');

    final wrong = await renderReview('hero_private_cards');
    expect(wrong.phase.name, 'feedbackWrong');
    expect(wrong.eyebrow, 'MISSED CLUE');
    expect(wrong.headline, isEmpty);
    expect(wrong.support, isNotEmpty);
    final selected = check.options
        .firstWhere((option) => option.id == 'hero_private_cards')
        .label;
    expect(find.text('Not this one: $selected'), findsOneWidget);
    expect(find.text('Right answer: Board cards'), findsOneWidget);
  });

  testWidgets(
    'F01 follow-up: real repair receipt keeps headline priority for unsure',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final task = Act0ShellStateV1.sample
          .worldById('world_1')
          .lessons
          .firstWhere((lesson) => lesson.lessonId == 'first_table_guide')
          .taskList
          .firstWhere(
            (entry) => entry.taskId == 'what_poker_is_table_read_transfer',
          );
      final check = placementQuickCheckRunnerV1(
        task.runner.copyWith(
          phase: Act0LessonPhaseV1.drill,
          teachingSteps: const <Act0TeachingStepV1>[],
        ),
        signalId: 'board_private_cards',
        checkIndex: 2,
        checkCount: 3,
      );
      const actualReceipt = 'Repair receipt: board clue still needs a recheck.';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Act0LessonRunnerShellV1(
              runner: check.copyWith(
                phase: Act0LessonPhaseV1.review,
                selectedOptionId: 'not_sure_yet',
                primaryCtaLabel: 'Next check',
              ),
              selectedTaskFamily: task.resolvedTaskFamily,
              tableVisualVariant: Act0ShellTableVisualVariantV1.refinedDev2,
              repairResultReceiptLine: actualReceipt,
              onBack: () {},
              onContinueTheory: () {},
              onChooseOption: (_) {},
              onContinueReview: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final guide = tester.widget<Act0LearningSceneGuideV3>(
        find.byType(Act0LearningSceneGuideV3),
      );
      expect(guide.phase, Act0LearningScenePhaseV3.feedbackSuboptimal);
      expect(guide.eyebrow, "LET'S CHECK THE CLUE");
      expect(guide.headline, actualReceipt);
      expect(guide.headline, isNot(contains('was right')));
      expect(guide.eyebrow, isNot('CORRECT READ'));
    },
  );
}
