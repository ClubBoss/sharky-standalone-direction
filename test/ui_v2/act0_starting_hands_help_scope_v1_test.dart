import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_starting_chart_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_starting_hands_reference_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TABLE-08.BASE: in a real lesson the starting-hands chart is offered inside
/// Help only after the answer, only where it is the lesson's evidence (hero
/// first in with two cards, correct answer = the chart's action), opens for the
/// hero's seat, and closes back to the same explanation. Tasks about reading
/// the table, pots, blinds or facing a raise never offer it.
void main() {
  ({Act0WorldCardV1 w, Act0LessonCardV1 l, Act0LessonTaskV1 k}) find1(
    String id,
  ) => [
    for (final w in Act0ShellStateV1.authoredCatalog.worlds)
      for (final l in w.lessons)
        for (final k in l.taskList)
          if (k.taskId == id) (w: w, l: l, k: k),
  ].first;

  bool offered(String id, {Act0ChartSeatV1? seat}) {
    final r = normalizeAct0SeatTapRunnerV1(find1(id).k.runner);
    final result = r.copyWith(
      phase: Act0LessonPhaseV1.review,
      selectedOptionId: r.options.first.id,
    );
    final got = act0StartingHandsSeatForResultV1(result);
    if (seat != null) expect(got, seat, reason: id);
    return got != null;
  }

  test('chart is offered only where it backs the lesson answer', () {
    expect(
      offered('button_advantage_button_open', seat: Act0ChartSeatV1.btn),
      isTrue,
    );
    expect(offered('apply_utg_fold', seat: Act0ChartSeatV1.utg), isTrue);
    // find-the-cards, pots, blinds and position-reading tasks
    for (final id in [
      'what_poker_is_find_hero',
      'w1_chips_starting_pot',
      'cards_ranks_suits_rank_drill',
      'blinds_pot_after_posts',
      'positions_button',
      'hand_discipline_buckets_premium',
    ]) {
      expect(offered(id), isFalse, reason: id);
    }
    // hero faces an open, so a first-in chart would be the wrong evidence
    for (final id in [
      'first_table_guide_first_decision',
      'cards_ranks_suits_premium_decision',
      'w2_narrow_three_bet_premium',
      'fold_discipline_discipline_stack_protect',
    ]) {
      expect(offered(id), isFalse, reason: id);
    }
    // blind seats are not covered by the first-in chart
    expect(offered('w3_play_from_blinds_small_blind_fold'), isFalse);
  });

  for (final (label, size, scale) in [
    ('393', const Size(393, 852), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
  ]) {
    testWidgets('help before and after the answer, $label', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final entry = find.byKey(const Key('act0_help_starting_hands'));
      final help = find.byKey(const Key('act0_shell_runner_glossary'));
      final cta = find.byKey(const Key('act0_shell_feedback_continue_cta'));

      Future<void> open(String id) async {
        final s = find1(id);
        await tester.pumpWidget(const SizedBox());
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
                taskId: id,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
      }

      Future<void> answer(String id) async {
        final r = normalizeAct0SeatTapRunnerV1(find1(id).k.runner);
        final o = r.options.first;
        final c = find.byKey(
          Key(
            (o.seatId ?? '').isNotEmpty
                ? 'act0_shell_seat_tap_${o.seatId}'
                : 'act0_shell_option_${o.id}',
          ),
        );
        await tester.ensureVisible(c);
        await tester.pumpAndSettle();
        await tester.tap(c);
        await tester.pumpAndSettle();
      }

      Future<void> openHelp() async {
        await tester.ensureVisible(help);
        await tester.tap(help);
        await tester.pumpAndSettle();
      }

      Future<void> closeHelp() async {
        await tester.tap(find.byKey(const Key('act0_glossary_close')));
        await tester.pumpAndSettle();
      }

      // Suitable preflop question.
      const good = 'button_advantage_button_open';
      await open(good);
      final question = normalizeAct0SeatTapRunnerV1(
        find1(good).k.runner,
      ).question;
      await openHelp();
      expect(entry, findsNothing, reason: 'no chart before the answer');
      expect(find.byKey(const Key('act0_starting_hand_AA')), findsNothing);
      await closeHelp();
      await answer(good);
      expect(cta, findsOneWidget);
      await openHelp();
      expect(entry, findsOneWidget, reason: 'chart offered after the answer');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      final chart = tester.widget<Act0StartingHandsReferenceV1>(
        find.byType(Act0StartingHandsReferenceV1),
      );
      expect(chart.taskSeat, Act0ChartSeatV1.btn);
      expect(find.text('6-max · BTN · First in'), findsOneWidget);
      await tester.tap(find.byKey(const Key('act0_starting_hands_close')));
      await tester.pumpAndSettle();
      await closeHelp();
      expect(find.byType(Act0StartingHandsReferenceV1), findsNothing);
      expect(cta, findsOneWidget, reason: 'back on the same explanation');
      expect(find.textContaining(question), findsWidgets);

      // Neighbouring tasks that are not chart decisions.
      for (final id in [
        'what_poker_is_find_hero',
        'first_table_guide_first_decision',
      ]) {
        await open(id);
        await answer(id);
        expect(cta, findsOneWidget, reason: id);
        await openHelp();
        expect(entry, findsNothing, reason: '$id offers no chart');
        await closeHelp();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
