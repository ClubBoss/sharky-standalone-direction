import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  // TABLE-01.TURN-STATE: the marker follows the existing choreography beats.
  // It is on the seat whose ring is lit and on no other, it is gone when the
  // action moves on, it never touches another plate, chip, card or marker, and
  // it never replaces the stack. Compact widths use the word line instead.
  for (final config in const [
    (Size(430, 932), 1.3, true),
    (Size(393, 852), 1.0, true),
    (Size(320, 568), 1.3, false),
  ]) {
    for (final id in const ['w4_bluff_purpose', 'actions_fold_drill']) {
      testWidgets(
        'turn marker follows the beats · $id ${config.$1.width} x${config.$2}',
        (tester) async {
          final (size, scale, masterTable) = config;
          final task = await pump(
            tester,
            id,
            size: size,
            scale: scale,
            toDecision: false,
          );
          final table = task.runner.table;
          final plan = act0TableChoreographyPlanForTableV1(table)!;
          final focus = <String>{
            for (var i = 0; i < plan.beats.length; i++)
              ?act0TableChoreographyFrameAfterBeatV1(plan, i).focusSeatId,
          }..remove(plan.heroSeatId);
          final marked = <String>{};
          var gaps = 0;
          var sawMarker = false;
          for (
            var ms = 160;
            ms < 160 + 500 * (plan.beats.length + 2);
            ms += 125
          ) {
            await tester.pump(Duration(milliseconds: ms == 160 ? 160 : 125));
            final here = <String>[];
            for (final seat in table.seats) {
              final ring = find.byKey(
                Key('act0_shell_seat_state_${seat.seatId}_activeFocus'),
              );
              final tag = find.byKey(
                Key('act0_shell_seat_turn_tag_${seat.seatId}'),
              );
              final sub = find.byKey(
                Key('act0_shell_seat_sublabel_${seat.seatId}'),
              );
              final word =
                  ring.evaluate().isNotEmpty &&
                  sub.evaluate().isNotEmpty &&
                  tester.widget<Text>(sub).data!.startsWith('To act');
              if (tag.evaluate().isNotEmpty || word) here.add(seat.seatId);
              if (ring.evaluate().isNotEmpty) {
                expect(
                  tag.evaluate().isNotEmpty || word,
                  isTrue,
                  reason: 'lit ring on ${seat.seatId} has a marker',
                );
              }
              if (tag.evaluate().isNotEmpty) {
                expect(
                  masterTable,
                  isTrue,
                  reason: 'tag only on the master table',
                );
                expect(word, isFalse);
                final stack = tester.widget<Text>(sub).data;
                expect(stack, matches(RegExp(r'^\d+(\.\d+)? BB$')));
                final box = tester.renderObject<RenderBox>(tag);
                final rect = box.localToGlobal(Offset.zero) & box.size;
                final others = find.byWidgetPredicate((w) {
                  final key = w.key;
                  if (key is! ValueKey<String>) return false;
                  final v = key.value;
                  if (v == 'act0_shell_seat_identity_${seat.seatId}' ||
                      v == 'act0_shell_bet_chip_owner_${seat.seatId}') {
                    return false;
                  }
                  return v.startsWith('act0_shell_seat_identity_') ||
                      v.startsWith('act0_shell_hero_identity_') ||
                      v.startsWith('act0_shell_bet_chip_owner_') ||
                      v.startsWith('act0_f7_hole_cards_') ||
                      v.startsWith('act0_shell_marker_') ||
                      v.startsWith('act0_shell_card_');
                });
                for (final e in others.evaluate()) {
                  final b = e.renderObject;
                  if (b is! RenderBox || !b.hasSize) continue;
                  final hit = rect.intersect(
                    b.localToGlobal(Offset.zero) & b.size,
                  );
                  expect(
                    hit.width > 0.5 && hit.height > 0.5,
                    isFalse,
                    reason:
                        'tag on ${seat.seatId} touches ${(e.widget.key! as ValueKey<String>).value}',
                  );
                }
              }
            }
            expect(
              here.length,
              lessThanOrEqualTo(1),
              reason: 'one turn marker: $here',
            );
            if (here.isNotEmpty) {
              expect(focus, contains(here.single));
              marked.add(here.single);
              sawMarker = true;
            } else if (sawMarker) {
              gaps++;
            }
          }
          expect(
            marked,
            focus,
            reason: 'every acting opponent is marked at its beat',
          );
          expect(
            gaps,
            greaterThan(0),
            reason: 'the marker leaves when the action moves',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
