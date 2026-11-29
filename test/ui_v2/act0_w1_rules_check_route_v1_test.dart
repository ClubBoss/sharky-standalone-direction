import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:poker_analyzer/services/app_settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_durable_learning_time_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_durable_retention_contract_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_learning_scene_v3.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_w1_rules_check_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _progressKey = 'act0_shell_progress_v1';
final _today = DateTime.utc(2026, 11, 20, 12);

Future<void> _mount(WidgetTester tester, {DateTime? clock}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      home: Act0ShellPreviewScreenV1(
        showPlacementOnStart: true,
        clock: Act0FixedUtcClockV1(clock ?? _today),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<Map<String, Object?>> _saved(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final prefs = await SharedPreferences.getInstance();
  return (jsonDecode(prefs.getString(_progressKey)!) as Map)
      .cast<String, Object?>();
}

Future<void> _tapKey(WidgetTester tester, String name) async {
  final target = find.byKey(Key(name)).hitTestable();
  expect(target, findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _runCheck(WidgetTester tester, int right) async {
  await _tapKey(tester, 'act0_shell_w1_start_check');
  await _answerCheck(tester, right);
}

Future<void> _answerCheck(WidgetTester tester, int right) async {
  for (final (index, question) in act0W1RulesQuestionsV1.indexed) {
    expect(find.text(question.question), findsWidgets);
    expect(find.text('Rules check · ${index + 1} of 10'), findsOneWidget);
    final runner = tester
        .widget<Act0LessonRunnerShellV1>(find.byType(Act0LessonRunnerShellV1))
        .runner;
    final hasCards =
        question.hero.isNotEmpty ||
        question.board.isNotEmpty ||
        question.opponent.isNotEmpty;
    expect(runner.hideTable, !hasCards);
    final table = find.byWidgetPredicate(
      (widget) => const [
        Key('act0_shell_table'),
        Key('act0_integrated_scene_perspective_table'),
        Key('act0_f7_dynamic_table'),
      ].contains(widget.key),
    );
    expect(table, hasCards ? findsWidgets : findsNothing);
    if (question.id == 'preflop_after_hj' ||
        question.id == 'postflop_two_left') {
      final seats = runner.table.seats;
      expect(seats.where((seat) => seat.isOccupied), hasLength(6));
      expect(runner.table.highlightedSeatIds, isEmpty);
      expect(
        seats.where((seat) => seat.isInHand).map((seat) => seat.seatId),
        unorderedEquals(
          question.id == 'preflop_after_hj'
              ? ['utg', 'co', 'btn', 'sb', 'bb']
              : ['sb', 'btn'],
        ),
      );
      expect(seats.singleWhere((seat) => seat.seatId == 'hj').isFolded, isTrue);
    }

    expect(find.text('Need a hint?'), findsNothing);
    expect(
      find.byKey(const Key('act0_shell_learning_scene_sharky_avatar')),
      findsNothing,
    );
    expect(find.byKey(const Key('act0_shell_feedback_card')), findsNothing);
    final choice = index < right
        ? question.correctChoice
        : (question.correctChoice + 1) % question.choices.length;
    await _tapKey(tester, 'act0_shell_option_choice_$choice');
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  void useViewport(
    WidgetTester tester, {
    required Size size,
    double textScale = 1,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  void usePhone(WidgetTester tester) =>
      useViewport(tester, size: const Size(393, 852));

  testWidgets('both entry choices fit a compact screen with large text', (
    tester,
  ) async {
    useViewport(tester, size: const Size(375, 667), textScale: 1.4);
    await _mount(tester);
    for (final id in [
      'act0_shell_w1_start_basics',
      'act0_shell_w1_start_check',
    ]) {
      final action = find.byKey(Key(id));
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
    }
    expect(find.text('Stop any time, no penalty'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _tapKey(tester, 'act0_shell_w1_start_check');
    expect(find.text('Rules check · 1 of 10'), findsOneWidget);
  });

  testWidgets(
    'basics opens one lesson explanation and then the first scored decision',
    (tester) async {
      usePhone(tester);
      await _mount(tester);
      await _tapKey(tester, 'act0_shell_w1_start_basics');
      Act0LessonRunnerShellV1 current() =>
          tester.widget(find.byType(Act0LessonRunnerShellV1));
      expect(current().selectedTaskId, 'what_poker_is_theory');
      expect(current().runner.teachingSteps, hasLength(1));
      final next = find.byKey(const Key('act0_shell_continue_cta'));
      expect(
        find.descendant(of: next, matching: find.text('Next')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('act0_shell_previous_cta')), findsNothing);
      expect(tester.getSize(next).height, greaterThanOrEqualTo(48));

      await tester.pump(const Duration(milliseconds: 900));
      await _tapKey(tester, 'act0_shell_continue_cta');
      expect(current().selectedTaskId, 'what_poker_is_find_hero');
      expect(current().runner.activeTeachingStep, isNull);
      expect(find.text('Which cards belong to you alone?'), findsWidgets);
      expect(find.text('Your start'), findsNothing);
      await _saved(tester);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('compact error keeps one answer receipt and full explanation', (
    tester,
  ) async {
    useViewport(tester, size: const Size(375, 667), textScale: 1.3);
    await _mount(tester);
    await _tapKey(tester, 'act0_shell_w1_start_basics');
    await tester.pump(const Duration(milliseconds: 900));
    await _tapKey(tester, 'act0_shell_continue_cta');
    final answer = find.text('The shared cards in the middle').hitTestable();
    expect(answer, findsOneWidget);
    await tester.tap(answer);
    await tester.pumpAndSettle();

    final guide = find.byKey(const Key('act0_shell_feedback_guide_viewport'));
    expect(guide, findsOneWidget);
    expect(
      find.descendant(
        of: guide,
        matching: find.textContaining('The shared cards in the middle'),
      ),
      findsNothing,
    );
    expect(
      find.text('Not this one: The shared cards in the middle'),
      findsOneWidget,
    );
    const explanation =
        'Everyone still playing can use the cards in the middle.';
    expect(
      find.descendant(of: guide, matching: find.text(explanation)),
      findsOneWidget,
    );
    final action = find.byKey(const Key('act0_shell_feedback_continue_cta'));
    final actionBefore = tester.getRect(action);
    expect(action.hitTestable(), findsOneWidget);
    await _tapKey(tester, 'act0_shell_feedback_full_explanation');
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text(explanation)),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: dialog, matching: find.text('Close')));
    await tester.pumpAndSettle();
    expect(tester.getRect(action), actionBefore);
    expect(action.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final variant in <({String label, Size size, double textScale})>[
    (label: '393x852', size: const Size(393, 852), textScale: 1),
    (label: '360x780', size: const Size(360, 780), textScale: 1),
    (label: '393x852 at 1.3x text', size: const Size(393, 852), textScale: 1.3),
  ]) {
    testWidgets(
      'later W1 theory pages stay complete and visibly advance on ${variant.label}',
      (tester) async {
        useViewport(tester, size: variant.size, textScale: variant.textScale);
        await _mount(tester);
        await _tapKey(tester, 'act0_shell_w1_start_basics');

        Act0LessonRunnerShellV1 current() =>
            tester.widget(find.byType(Act0LessonRunnerShellV1));
        Act0LearningSceneGuideV3 guide() =>
            tester.widget(find.byType(Act0LearningSceneGuideV3));
        ScrollableState supportScroll() => tester.state<ScrollableState>(
          find.descendant(
            of: find.byKey(
              const Key('act0_learning_scene_v3_theory_support_scroll'),
            ),
            matching: find.byType(Scrollable),
          ),
        );
        final table = find.byWidgetPredicate(
          (widget) => const <Key>[
            Key('act0_shell_table'),
            Key('act0_integrated_scene_perspective_table'),
            Key('act0_f7_dynamic_table'),
          ].contains(widget.key),
        );
        void expectStableTable(Rect expected) {
          final actual = tester.getRect(table.first);
          expect(actual.left, closeTo(expected.left, 0.5));
          expect(actual.top, closeTo(expected.top, 0.5));
          expect(actual.width, closeTo(expected.width, 0.5));
          expect(actual.height, closeTo(expected.height, 0.5));
        }

        // The earlier canonical theory route keeps the full source readable,
        // including its bounded-scroll fallback at enlarged text, and moving
        // to the first decision does not resize the physical table.
        expect(current().selectedTaskId, 'what_poker_is_theory');
        expect(table, findsWidgets);
        final firstTheoryTableRect = tester.getRect(table.first);
        final firstTheoryScroll = supportScroll();
        if (firstTheoryScroll.position.maxScrollExtent > 0) {
          firstTheoryScroll.position.jumpTo(
            firstTheoryScroll.position.maxScrollExtent,
          );
          await tester.pump();
          expect(
            firstTheoryScroll.position.pixels,
            closeTo(firstTheoryScroll.position.maxScrollExtent, 0.01),
          );
          firstTheoryScroll.position.jumpTo(0);
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 900));
        await _tapKey(tester, 'act0_shell_continue_cta');
        expectStableTable(firstTheoryTableRect);
        await _tapKey(tester, 'act0_shell_option_bottom');
        await _tapKey(tester, 'act0_shell_feedback_continue_cta');

        Future<void> expectReadablePage(Rect expectedTableRect) async {
          final scroll = supportScroll();
          if (variant.textScale <= 1) {
            expect(scroll.position.maxScrollExtent, 0);
          } else if (scroll.position.maxScrollExtent > 0) {
            scroll.position.jumpTo(scroll.position.maxScrollExtent);
            await tester.pump();
            expect(
              scroll.position.pixels,
              closeTo(scroll.position.maxScrollExtent, 0.01),
            );
            scroll.position.jumpTo(0);
            await tester.pump();
          }
          final next = find.byKey(const Key('act0_shell_continue_cta'));
          expect(next.hitTestable(), findsOneWidget);
          expect(
            tester.getRect(next).bottom,
            lessThanOrEqualTo(variant.size.height),
          );
          expectStableTable(expectedTableRect);
        }

        expect(current().selectedTaskId, 'first_table_guide_one_clear_choice');
        expect(current().runner.activeTeachingStep, isNotNull);
        expect(guide().headline, 'Your cards and the board.');
        final teachingTableRect = tester.getRect(table.first);
        final visiblePages = <String>[guide().support];
        await expectReadablePage(teachingTableRect);

        // Page two must expose a real Back action. Returning to page one and
        // advancing again must restore the same second page and table bounds.
        await tester.pump(const Duration(milliseconds: 900));
        await _tapKey(tester, 'act0_shell_continue_cta');
        expect(current().runner.activeTeachingStep, isNotNull);
        final secondPage = guide().support;
        expect(secondPage, isNot(visiblePages.first));
        await expectReadablePage(teachingTableRect);
        expect(
          find.byKey(const Key('act0_shell_previous_cta')).hitTestable(),
          findsOneWidget,
        );
        await _tapKey(tester, 'act0_shell_previous_cta');
        expect(guide().support, visiblePages.first);
        await expectReadablePage(teachingTableRect);
        await _tapKey(tester, 'act0_shell_continue_cta');
        expect(guide().support, secondPage);
        visiblePages.add(secondPage);
        await expectReadablePage(teachingTableRect);

        var reachedDecision = false;
        for (var step = 0; step < 6; step++) {
          final previous = guide().support;
          await tester.pump(const Duration(milliseconds: 900));
          await _tapKey(tester, 'act0_shell_continue_cta');
          if (current().runner.activeTeachingStep == null) {
            reachedDecision = true;
            expect(
              tester
                  .widget<Text>(
                    find.byKey(const Key('act0_integrated_scene_prompt')),
                  )
                  .data,
              'Which description matches the cards on this table?',
            );
            break;
          }
          final next = guide().support;
          expect(next, isNot(previous));
          visiblePages.add(next);
          await expectReadablePage(teachingTableRect);
        }

        const authoredBody =
            'Count your cards and the shared cards separately. '
            'The middle can be empty while you already have two cards. '
            'Look beside your seat first, then look at the middle. '
            'Count each group on its own even when one group has no cards.';
        expect(visiblePages, hasLength(greaterThan(1)));
        expect(visiblePages.toSet(), hasLength(visiblePages.length));
        expect(visiblePages.join(' '), authoredBody);
        expect(reachedDecision, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('answers use one light tap without exposing quiz results', (
    tester,
  ) async {
    usePhone(tester);
    final calls = <Object?>[];
    final platform = tester.binding.defaultBinaryMessenger;
    platform.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
      return null;
    });
    addTearDown(
      () => platform.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final settings = AppSettingsService.instance;
    await settings.load();
    addTearDown(() => settings.setHapticsEnabled(true));

    await _mount(tester);
    await _tapKey(tester, 'act0_shell_w1_start_check');
    final first = act0W1RulesQuestionsV1[0];
    final second = act0W1RulesQuestionsV1[1];
    final third = act0W1RulesQuestionsV1[2];
    await _tapKey(tester, 'act0_shell_option_choice_${first.correctChoice}');
    final wrong = (second.correctChoice + 1) % second.choices.length;
    await _tapKey(tester, 'act0_shell_option_choice_$wrong');
    expect(calls, [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.lightImpact',
    ]);
    expect(find.byKey(const Key('act0_shell_feedback_card')), findsNothing);
    await settings.setHapticsEnabled(false);
    await _tapKey(tester, 'act0_shell_option_choice_${third.correctChoice}');
    expect(calls, hasLength(2));
  });

  testWidgets('ordinary wrong and correct decisions use light haptics', (
    tester,
  ) async {
    usePhone(tester);
    final calls = <Object?>[];
    final platform = tester.binding.defaultBinaryMessenger;
    platform.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
      return null;
    });
    addTearDown(
      () => platform.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await AppSettingsService.instance.load();
    await _mount(tester);
    await _tapKey(tester, 'act0_shell_w1_start_basics');
    await tester.pump(const Duration(milliseconds: 900));
    await _tapKey(tester, 'act0_shell_continue_cta');
    Act0LessonRunnerShellV1 current() =>
        tester.widget(find.byType(Act0LessonRunnerShellV1));
    final wrong = current().runner.options.firstWhere(
      (option) => !option.isCorrect,
    );
    await _tapKey(tester, 'act0_shell_option_${wrong.id}');
    expect(calls, ['HapticFeedbackType.lightImpact']);
    await _tapKey(tester, 'act0_shell_feedback_continue_cta');
    for (
      var step = 0;
      step < 5 && current().runner.activeTeachingStep != null;
      step++
    ) {
      await tester.pump(const Duration(milliseconds: 900));
      final theory = find.byKey(const Key('act0_shell_theory_continue_cta'));
      await _tapKey(
        tester,
        theory.evaluate().isNotEmpty
            ? 'act0_shell_theory_continue_cta'
            : 'act0_shell_continue_cta',
      );
    }
    final correct = current().runner.options.singleWhere(
      (option) => option.isCorrect,
    );
    final optionKey = 'act0_shell_option_${correct.id}';
    await _tapKey(
      tester,
      find.byKey(Key(optionKey)).evaluate().isNotEmpty
          ? optionKey
          : 'act0_shell_seat_tap_${correct.seatId}',
    );
    expect(calls, [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.lightImpact',
    ]);
    await _saved(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Learn step two agrees with the lesson it opens', (tester) async {
    usePhone(tester);
    SharedPreferences.setMockInitialValues({
      'onboardingCompleted': true,
      _progressKey: jsonEncode({
        'schemaVersion': 18,
        'completedTaskIds': ['what_poker_is_theory'],
        'completedLessonIds': [],
        'skippedTaskIds': [],
        'selectedWorldId': 'world_1',
        'selectedLessonId': 'what_poker_is',
        'selectedTaskId': 'what_poker_is_find_hero',
        'earnedXp': 5,
      }),
    });
    await _mount(tester);
    await _tapKey(tester, 'act0_shell_nav_learn');
    final step = tester
        .widget<Text>(
          find.byKey(const Key('act0_shell_current_mission_step_band')),
        )
        .data;
    final start = find.byKey(const Key('act0_shell_current_mission_cta'));
    await tester.ensureVisible(start);
    expect(
      find.descendant(of: start, matching: find.text('Continue')),
      findsOneWidget,
    );
    await _tapKey(tester, 'act0_shell_current_mission_cta');
    final opened = tester.widget<Act0LessonRunnerShellV1>(
      find.byType(Act0LessonRunnerShellV1),
    );
    expect(opened.selectedTaskId, 'what_poker_is_find_hero');
    expect(opened.runner.beatIndex, 2);
    expect(opened.runner.question, 'Which cards belong to you alone?');
    expect(find.text(opened.runner.question), findsWidgets);
    expect(
      step,
      'Current step ${opened.runner.beatIndex} of ${opened.runner.beatCount} · ${opened.runner.question}',
    );
  });

  for (final correct in [9, 10]) {
    testWidgets(
      '$correct correct opens W2 with only check XP, including after restart',
      (tester) async {
        usePhone(tester);
        await _mount(tester);
        await _runCheck(tester, correct);
        expect(find.text('Your start'), findsOneWidget);
        expect(
          find.text('W1 passed by test. You start at W2.'),
          findsOneWidget,
        );
        final saved = await _saved(tester);
        expect(
          saved['earnedXp'],
          correct * Act0W1RulesResultV1.xpPerCorrectAnswer,
        );
        expect(saved['completedTaskIds'], isEmpty);
        expect(saved['skippedTaskIds'], isEmpty);
        expect(saved['selectedWorldId'], 'world_2');
        expect(saved['w1RulesBestScore'], correct);
        await _tapKey(tester, 'act0_shell_w1_rules_continue');
        expect(
          tester
              .widget<Act0LessonRunnerShellV1>(
                find.byType(Act0LessonRunnerShellV1),
              )
              .selectedWorldId,
          'world_2',
        );
        expect(find.text('You are first in.'), findsOneWidget);
        expect(find.textContaining('AA–QQ', findRichText: true), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        await _mount(tester);
        expect(
          find.byKey(const Key('act0_shell_w1_start_check')),
          findsNothing,
        );
        expect((await _saved(tester))['w1RulesBestScore'], correct);
      },
    );
  }

  testWidgets(
    'eight correct keeps W1 and schedules only the missed questions',
    (tester) async {
      usePhone(tester);
      await _mount(tester);
      await _runCheck(tester, 8);
      expect(find.text('Start with W1.'), findsOneWidget);
      expect(find.text('Focus: Price to call, All-in bets'), findsOneWidget);
      final saved = await _saved(tester);
      expect(saved['selectedWorldId'], 'world_1');
      expect(saved['w1RulesBestScore'], 8);
      expect(
        saved['w1RulesFocusTaskIds'],
        unorderedEquals([
          'w1_rules_check_raise_call_price',
          'w1_rules_check_uncalled_all_in',
        ]),
      );
      final retention = saved['durableRetentionHistory'] as List;
      expect(retention, hasLength(2));
      expect(
        retention.map((row) => (row as Map)['nextDueAtUtc']),
        everyElement(_today.add(const Duration(days: 1)).toIso8601String()),
      );
      await _tapKey(tester, 'act0_shell_w1_rules_continue');
      expect(
        tester
            .widget<Act0LessonRunnerShellV1>(
              find.byType(Act0LessonRunnerShellV1),
            )
            .selectedWorldId,
        'world_1',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await _mount(tester, clock: _today.add(const Duration(hours: 25)));
      await tester.tap(find.byKey(const Key('act0_shell_nav_review')));
      await tester.pumpAndSettle();
      expect(find.text('2 reviews due'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('act0_academy_review_leaf_start_due')),
      );
      await _tapKey(tester, 'act0_academy_review_leaf_start_due');
      expect(
        tester
            .widget<Act0LessonRunnerShellV1>(
              find.byType(Act0LessonRunnerShellV1),
            )
            .selectedTaskId,
        startsWith('w1_rules_check_'),
      );
    },
  );

  testWidgets('passing a retake clears only the old check reviews', (
    tester,
  ) async {
    usePhone(tester);
    final dueAt = _today.add(const Duration(days: 1));
    final lessonReview = Act0DurableRetentionFamilyV1(
      conceptFamilyId: 'hero_cards',
      worldId: 'world_1',
      sourceLessonId: 'what_poker_is',
      sourceTaskId: 'what_poker_is_find_hero',
      retentionState: Act0RetentionStateV1.recoveredPendingSpacedReview,
      nextDueAtUtc: dueAt,
      lastSpacedReviewAtUtc: null,
      spacedSuccessStage: 0,
      lapseCount: 0,
      incorrectCount: 1,
      correctCount: 1,
      lastRecordedAtUtc: _today,
      lastCreatedOrder: 2,
      lastSessionId: 'review-regression',
      lastReviewKind: Act0ReviewKindV1.immediateRepair,
      hasLegacyUnspacedEvidence: false,
    );
    SharedPreferences.setMockInitialValues({
      _progressKey: jsonEncode({
        'schemaVersion': 18,
        'completedTaskIds': ['what_poker_is_theory'],
        'completedLessonIds': [],
        'skippedTaskIds': [],
        'selectedWorldId': 'world_1',
        'selectedLessonId': 'what_poker_is',
        'selectedTaskId': 'what_poker_is_find_hero',
        'earnedXp': 5,
        'durableRetentionHistory': [lessonReview.toPayload()],
      }),
    });
    await _mount(tester);

    Future<void> openSettingsCheck() async {
      await tester.tap(find.text('You').last);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'act0_academy_you_leaf_settings');
      await tester.ensureVisible(
        find.byKey(const Key('act0_academy_settings_leaf_placement')),
      );
      await _tapKey(tester, 'act0_academy_settings_leaf_placement');
    }

    await openSettingsCheck();
    await _answerCheck(tester, 8);
    final failed = await _saved(tester);
    expect(failed['earnedXp'], 21);
    expect(failed['durableRetentionHistory'], hasLength(3));

    await tester.pumpWidget(const SizedBox.shrink());
    await _mount(tester, clock: _today.add(const Duration(hours: 1)));
    await openSettingsCheck();
    await _answerCheck(tester, 10);
    final passed = await _saved(tester);
    expect(passed['earnedXp'], 25);
    expect(passed['w1RulesFocusTaskIds'], isNull);
    expect(passed['durableRetentionHistory'], [lessonReview.toPayload()]);

    await tester.pumpWidget(const SizedBox.shrink());
    await _mount(tester, clock: _today.add(const Duration(hours: 25)));
    await tester.tap(find.text('You').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('act0_academy_you_leaf_settings')),
    );
    await _tapKey(tester, 'act0_academy_you_leaf_settings');
    expect(find.text('Take the W1 rules check'), findsNothing);
    expect(find.text('Replay Welcome'), findsNothing);
    await _tapKey(tester, 'act0_academy_settings_leaf_back');
    final skills = find.byKey(const Key('act0_w14_skills'));
    await tester.ensureVisible(skills);
    await _tapKey(tester, 'act0_w14_skills');
    expect(find.text('Topics checked in the W1 rules check'), findsOneWidget);
    final topics = act0W1RulesQuestionsV1.map((item) => item.topic).toSet();
    expect(find.text(topics.join(' · ')), findsOneWidget);

    await tester.tap(find.byKey(const Key('act0_shell_nav_review')));
    await tester.pumpAndSettle();
    expect(find.text('1 review due'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('act0_academy_review_leaf_start_due')),
    );
    await _tapKey(tester, 'act0_academy_review_leaf_start_due');
    expect(
      tester
          .widget<Act0LessonRunnerShellV1>(find.byType(Act0LessonRunnerShellV1))
          .selectedTaskId,
      lessonReview.sourceTaskId,
    );
  });

  testWidgets('old saved progress opens without a W1 check', (tester) async {
    usePhone(tester);
    SharedPreferences.setMockInitialValues({
      _progressKey: jsonEncode({
        'schemaVersion': 18,
        'completedTaskIds': ['what_poker_is_theory'],
        'completedLessonIds': [],
        'skippedTaskIds': [],
        'selectedWorldId': 'world_1',
        'selectedLessonId': 'what_poker_is',
        'selectedTaskId': 'what_poker_is_find_hero',
        'earnedXp': 5,
      }),
    });
    await _mount(tester);
    expect(find.byKey(const Key('act0_shell_w1_start_basics')), findsNothing);
    expect(find.text('Your saved progress could not be read.'), findsNothing);
    expect(find.text('Learn'), findsWidgets);
    final saved = await _saved(tester);
    expect(saved['earnedXp'], 5);
    expect(saved['completedTaskIds'], ['what_poker_is_theory']);
  });

  testWidgets('leaving the check before answering starts W1 without an award', (
    tester,
  ) async {
    usePhone(tester);
    await _mount(tester);
    await _tapKey(tester, 'act0_shell_w1_start_check');
    await _tapKey(tester, 'act0_shell_runner_back');
    expect(find.text('Your start'), findsNothing);
    final saved = await _saved(tester);
    expect(saved['selectedWorldId'], 'world_1');
    expect(saved['earnedXp'], 0);
    expect(saved['w1RulesFocusTaskIds'], isNull);
  });
}
