import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';

import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

import '../support/act0_source_choreography_test_wait_v1.dart';

/// C/V7 TABLE-01.TURN-STATE / FOLD-STATE: a seat answer must end in a mark,
/// not in ring colour alone; an unpicked seat stops looking tappable while its
/// hit target stays; whose turn it is carries a word as well as a ring.
void main() {
  Future<Act0LessonTaskV1> pump(
    WidgetTester tester,
    String taskId, {
    Act0LessonPhaseV1 phase = Act0LessonPhaseV1.drill,
    String? selected,
    Size size = const Size(393, 852),
    double scale = 1.0,
    bool toDecision = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (kAct0R58MasterTable) {
      await tester.runAsync(() async {
        await Act0F7SceneGateV1.masterTableStore.warmUp();
        await Act0F7SceneGateV1.premiumStore.warmUp();
      });
    }
    late Act0LessonTaskV1 task;
    late Act0WorldCardV1 world;
    late Act0LessonCardV1 lesson;
    for (final w in Act0ShellStateV1.sample.worlds) {
      for (final l in w.lessons) {
        for (final t in l.taskList) {
          if (t.taskId == taskId) {
            task = t;
            world = w;
            lesson = l;
          }
        }
      }
    }
    final source = task.runner;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: Scaffold(
          body: SafeArea(
            child: Act0LessonRunnerShellV1(
              runner: source.copyWith(
                phase: phase,
                teachingStepIndex: source.teachingSteps.length,
                selectedOptionId: selected,
              ),
              worldNumber: world.worldNumber,
              selectedWorldId: world.worldId,
              selectedLessonId: lesson.lessonId,
              selectedTaskId: taskId,
              selectedTaskFamily: task.resolvedTaskFamily,
              compositionFamily: task.resolvedCompositionFamily,
              tablePresentation: task.tablePresentation,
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
    await tester.pumpAndSettle();
    if (toDecision) {
      await pumpSourceChoreographyToDecisionV1(tester, source.table);
    }
    return task;
  }

  Finder glyph(String seatId, String name) =>
      find.byKey(Key('act0_shell_seat_glyph_${seatId}_$name'));

  Finder anyGlyph(String name) => find.byWidgetPredicate((w) {
    final key = w.key;
    return key is ValueKey<String> &&
        key.value.startsWith('act0_shell_seat_glyph_') &&
        key.value.endsWith('_$name');
  });

  const taskId = 'w11_first_in_seat';

  for (final size in const [Size(393, 852), Size(430, 932)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('offered seats carry the touch glyph, Folded included · '
          '${size.width} x$scale', (tester) async {
        final task = await pump(tester, taskId, size: size, scale: scale);
        final offered = task.runner.options
            .where((o) => o.seatId != null)
            .map((o) => o.seatId!)
            .toList();
        expect(offered.length, 3);
        final folded = task.runner.table.seats
            .where((s) => s.isFolded && offered.contains(s.seatId))
            .map((s) => s.seatId)
            .toList();
        expect(folded, isNotEmpty, reason: 'task must offer a Folded seat');
        for (final id in offered) {
          expect(glyph(id, 'offer'), findsOneWidget, reason: id);
          expect(find.byKey(Key('act0_shell_seat_tap_$id')), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'wrong pick ends in ✕, the answer in ✓, others stop offering · '
        '${size.width} x$scale',
        (tester) async {
          final probe = await pump(tester, taskId, size: size, scale: scale);
          final wrong = probe.runner.options.firstWhere(
            (o) => o.seatId != null && !o.isCorrect,
          );
          final right = probe.runner.options.firstWhere(
            (o) => o.seatId != null && o.isCorrect,
          );
          final other = probe.runner.options.firstWhere(
            (o) => o.seatId != null && !o.isCorrect && o.id != wrong.id,
          );
          await pump(
            tester,
            taskId,
            phase: Act0LessonPhaseV1.review,
            selected: wrong.id,
            size: size,
            scale: scale,
          );
          expect(glyph(wrong.seatId!, 'wrong'), findsOneWidget);
          expect(glyph(right.seatId!, 'answer'), findsOneWidget);
          expect(glyph(other.seatId!, 'seat'), findsOneWidget);
          expect(find.byIcon(Icons.touch_app_rounded), findsNothing);
          for (final o in [wrong, right, other]) {
            expect(
              find.byKey(Key('act0_shell_seat_tap_${o.seatId}')),
              findsOneWidget,
              reason: 'hit target of ${o.seatId} is unchanged',
            );
          }
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('right pick ends in ✓ and nothing else offers · '
          '${size.width} x$scale', (tester) async {
        final probe = await pump(tester, taskId, size: size, scale: scale);
        final right = probe.runner.options.firstWhere(
          (o) => o.seatId != null && o.isCorrect,
        );
        await pump(
          tester,
          taskId,
          phase: Act0LessonPhaseV1.review,
          selected: right.id,
          size: size,
          scale: scale,
        );
        expect(glyph(right.seatId!, 'right'), findsOneWidget);
        expect(anyGlyph('offer'), findsNothing);
        expect(anyGlyph('wrong'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'an opponent whose turn it is says so in words, no stack to keep',
    (tester) async {
      await pump(tester, 'w4_checkpoint_table_purpose_price');
      final tag = find.byKey(const Key('act0_shell_seat_turn_tag_bb'));
      expect(tag, findsOneWidget);
      expect(find.descendant(of: tag, matching: find.text('To act')), findsOne);
    },
  );

  for (final size in const [Size(393, 852), Size(430, 932)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('a wrong Hero pick gets ✕ and keeps You · '
          '${size.width} x$scale', (tester) async {
        final probe = await pump(
          tester,
          'w4_price_find_bettor',
          size: size,
          scale: scale,
        );
        final hero = probe.runner.table.heroSeatId;
        final option = probe.runner.options.firstWhere(
          (o) => o.seatId == hero && !o.isCorrect,
        );
        await pump(
          tester,
          'w4_price_find_bettor',
          phase: Act0LessonPhaseV1.review,
          selected: option.id,
          size: size,
          scale: scale,
        );
        final mark = find.byKey(
          Key('act0_shell_hero_answer_mark_${hero}_wrong'),
        );
        expect(mark, findsOneWidget);
        expect(
          find.descendant(of: mark, matching: find.byIcon(Icons.close_rounded)),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('act0_shell_wave1_hero_you_badge')),
          findsOneWidget,
        );
        expect(find.text('You'), findsWidgets);
        expect(find.byKey(Key('act0_shell_seat_tap_$hero')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the turn tag appears beside a non-empty stack · '
          '${size.width} x$scale', (tester) async {
        final task = await pump(
          tester,
          'w4_bluff_purpose',
          size: size,
          scale: scale,
          toDecision: false,
        );
        final table = task.runner.table;
        final plan = act0TableChoreographyPlanForTableV1(table)!;
        String? seen;
        for (
          var beat = 0;
          beat <= plan.beats.length + 1 && seen == null;
          beat++
        ) {
          await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 500));
          for (final seat in table.seats.where(
            (s) => s.seatId != table.heroSeatId,
          )) {
            final active = find.byKey(
              Key('act0_shell_seat_state_${seat.seatId}_activeFocus'),
            );
            final sub = find.byKey(
              Key('act0_shell_seat_sublabel_${seat.seatId}'),
            );
            if (active.evaluate().isEmpty || sub.evaluate().isEmpty) continue;
            final stack = tester.widget<Text>(sub).data!;
            if (!stack.endsWith('BB') || stack.startsWith('To act')) continue;
            expect(
              find.byKey(Key('act0_shell_seat_turn_tag_${seat.seatId}')),
              findsOneWidget,
              reason: 'active ${seat.seatId} with stack $stack has a tag',
            );
            expect(stack, matches(RegExp(r'^\d+(\.\d+)? BB$')));
            seen = seat.seatId;
          }
        }
        expect(
          seen,
          isNotNull,
          reason: 'a beat shows an active seat with a stack',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a right Hero pick gets ✓', (tester) async {
    final probe = await pump(tester, 'position_six_seats_positions_button');
    final hero = probe.runner.table.heroSeatId;
    final option = probe.runner.options.firstWhere(
      (o) => o.seatId == hero && o.isCorrect,
    );
    await pump(
      tester,
      'position_six_seats_positions_button',
      phase: Act0LessonPhaseV1.review,
      selected: option.id,
    );
    expect(
      find.byKey(Key('act0_shell_hero_answer_mark_${hero}_right')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('act0_shell_wave1_hero_you_badge')),
      findsOneWidget,
    );
  });
}
