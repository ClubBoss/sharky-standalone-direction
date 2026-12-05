import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_glossary_sheet_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_scene_v3.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_sharky_coach_phrase_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_sharky_presence_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_welcome_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_components_v1.dart';
import 'package:poker_analyzer/ui_v2/app_root.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final expression = find.byType(Act0SkinSharkyExpressionV1);
  final legacyMascot = find.byType(Act0SharkyPresenceMascotV1);
  void expectSlot(WidgetTester tester, Act0SkinSharkyMomentV1? allowed) {
    expect(legacyMascot, findsNothing);
    if (allowed == null) {
      expect(expression, findsNothing);
    } else {
      expect(expression, findsOneWidget);
      expect(
        tester.widget<Act0SkinSharkyExpressionV1>(expression).moment,
        allowed,
      );
    }
  }

  testWidgets('Sharky stays off the shell tabs and Settings', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboardingCompleted': true,
      'act0_welcome_completed_v1': true,
    });
    await tester.pumpWidget(const AppRoot(debugLegacyPlacementOnStart: true));
    await tester.pumpAndSettle();
    for (final tab in ['home', 'learn', 'play', 'review', 'profile']) {
      await tester.tap(find.byKey(Key('act0_shell_nav_$tab')));
      await tester.pumpAndSettle();
      expectSlot(tester, null);
    }
    await tester.tap(find.byKey(const Key('act0_academy_you_leaf_settings')));
    await tester.pumpAndSettle();
    expectSlot(tester, null);
  });

  testWidgets('Welcome and Result use their assigned expressions', (
    tester,
  ) async {
    Future<void> show(Widget child) =>
        tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await show(Act0WelcomeShellV1(replayMode: false, onCompleted: () {}));
    expectSlot(tester, Act0SkinSharkyMomentV1.idle);
    expect(tester.getSize(expression), const Size.square(56));
    for (final independent in [null, 1]) {
      await show(
        Act0BlockCompletionShellV1(
          summary: Act0BlockCompletionSummaryV1(
            lessonTitle: 'Read the table',
            xpEarned: 10,
            errorCount: 0,
            taskCount: 1,
            correctCount: 1,
            startLevel: 1,
            endLevel: 1,
            startXp: 0,
            endXp: 10,
            xpTarget: 100,
            curriculumCompleted: true,
            independentCount: independent,
          ),
          onContinue: () {},
          onBackToMap: () {},
        ),
      );
      expectSlot(
        tester,
        independent == null
            ? Act0SkinSharkyMomentV1.idle
            : Act0SkinSharkyMomentV1.lessonDone,
      );
      final image = tester.widget<Image>(
        find.descendant(of: expression, matching: find.byType(Image)),
      );
      expect(
        (image.image as AssetImage).assetName,
        independent == null
            ? endsWith('sharky_neutral_fallback_v1.png')
            : endsWith('r59/sharky-earned-120pt@3x.png'),
      );
    }
  });

  testWidgets('decision and ordinary correct feedback have no Sharky slot', (
    tester,
  ) async {
    for (final (phase, grade, assisted, slot) in [
      (Act0LearningScenePhaseV3.tableTask, null, false, null),
      (
        Act0LearningScenePhaseV3.feedbackCorrect,
        Act0SkinFeedbackGradeV1.correct,
        false,
        null,
      ),
      (
        Act0LearningScenePhaseV3.feedbackWrong,
        Act0SkinFeedbackGradeV1.wrong,
        false,
        Act0SkinSharkyMomentV1.mistake,
      ),
      (
        Act0LearningScenePhaseV3.feedbackCorrect,
        Act0SkinFeedbackGradeV1.assisted,
        true,
        Act0SkinSharkyMomentV1.hint,
      ),
      (
        Act0LearningScenePhaseV3.feedbackCorrect,
        Act0SkinFeedbackGradeV1.repaired,
        true,
        Act0SkinSharkyMomentV1.selfFix,
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Act0LearningSceneGuideV3(
              phase: phase,
              feedbackGrade: grade,
              isAssistedFeedback: assisted,
              sharkyState: Act0SharkyCompanionStateV1.neutral,
              eyebrow: 'Feedback',
              headline: 'Read the table',
              support: 'Look at the pot.',
            ),
          ),
        ),
      );
      expectSlot(tester, slot);
    }
  });

  for (final (viewport, scale, feedbackSize, helpSize) in [
    (const Size(393, 852), 1.0, 72.0, 72.0),
    (const Size(375, 667), 1.0, 56.0, 48.0),
    (const Size(393, 852), 1.3, 56.0, 48.0),
    (const Size(375, 667), 1.3, 56.0, 48.0),
  ]) {
    testWidgets('Coach presence fits $viewport at $scale×', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Act0LearningSceneGuideV3(
              phase: Act0LearningScenePhaseV3.feedbackCorrect,
              sharkyState: Act0SharkyCompanionStateV1.confirm,
              feedbackGrade: Act0SkinFeedbackGradeV1.correct,
              approvedReaction: Act0SkinSharkyMomentV1.selfFix,
              eyebrow: 'Correct read',
              headline: 'Recheck confirmed',
              support: 'The same clue is marked.',
            ),
          ),
        ),
      );
      expectSlot(tester, Act0SkinSharkyMomentV1.selfFix);
      expect(tester.getSize(expression), Size.square(feedbackSize));
      final reason = find.text('The same clue is marked.');
      expect(reason.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(reason).left,
        greaterThan(tester.getRect(expression).right),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAct0GlossarySheetV1(
                  context,
                  taskText: 'On the flop',
                  tools: const {},
                ),
                child: const Text('Open help'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open help'));
      await tester.pumpAndSettle();
      expectSlot(tester, Act0SkinSharkyMomentV1.hint);
      expect(tester.getSize(expression), Size.square(helpSize));
      expect(find.text('Flop').hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const Key('act0_glossary_close')));
      await tester.pumpAndSettle();
      expectSlot(tester, null);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A source-confirmed recheck can use the repair reaction', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Act0LearningSceneGuideV3(
            phase: Act0LearningScenePhaseV3.feedbackCorrect,
            sharkyState: Act0SharkyCompanionStateV1.confirm,
            feedbackGrade: Act0SkinFeedbackGradeV1.correct,
            approvedReaction: Act0SkinSharkyMomentV1.selfFix,
            eyebrow: 'Correct read',
            headline: 'Recheck confirmed',
            support: 'The same clue is marked.',
          ),
        ),
      ),
    );
    expectSlot(tester, Act0SkinSharkyMomentV1.selfFix);
    final image = tester.widget<Image>(
      find.descendant(of: expression, matching: find.byType(Image)),
    );
    expect(
      (image.image as AssetImage).assetName,
      endsWith('r59/sharky-self-repair-56pt@3x.png'),
    );
  });
}
