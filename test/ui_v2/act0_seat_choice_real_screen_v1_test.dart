import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_preview_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Seat choice through the real lesson screen (Act0ShellPreviewScreenV1, the
/// production runner with its seat-tap normalisation): real taps, real state
/// change. Before the answer every visible seat, folded ones included, is a
/// choosable button and nothing gives the right seat away. After it, the
/// result is spoken once, shown by a mark that is not only a colour, and no
/// seat offers a tap any more. Cards stay separate elements, none revealed.
///
/// Flutter semantics only; VoiceOver was not run.
const _scenes = [
  'positions_button', // hero is an option
  'positions_utg', // hero is an option
  'blinds_first_actor', // opponents only
  'w4_price_find_bettor', // folded seats offered, hero acts
  'w8_effective_stack_seat', // stacks + folded seats
  'w11_first_in_seat', // folded seat is the answer family
];

class _Seat {
  _Seat(this.id, this.hero, this.folded, this.correct);
  final String id;
  final bool hero;
  final bool folded;
  final bool correct;
}

void main() {
  for (final id in _scenes) {
    for (final pick in ['correct', 'wrong', 'hero', 'folded']) {
      testWidgets('seat choice, real screen: $id picks $pick', (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final row = [
          for (final w in Act0ShellStateV1.authoredCatalog.worlds)
            for (final l in w.lessons)
              for (final k in l.taskList)
                if (k.taskId == id) (w: w, l: l, k: k),
        ].single;
        final runner = normalizeAct0SeatTapRunnerV1(row.k.runner);
        final bySeat = {for (final s in runner.table.seats) s.seatId: s};
        final seats = <_Seat>[
          for (final o in runner.options)
            if ((o.seatId ?? '').isNotEmpty)
              _Seat(
                o.seatId!,
                bySeat[o.seatId]?.isHero ?? false,
                bySeat[o.seatId]?.isFolded ?? false,
                o.isCorrect,
              ),
        ];
        final _Seat? chosen = switch (pick) {
          'correct' => seats.where((s) => s.correct).firstOrNull,
          'wrong' =>
            seats.where((s) => !s.correct && !s.hero && !s.folded).firstOrNull,
          'hero' => seats.where((s) => s.hero).firstOrNull,
          _ => seats.where((s) => s.folded).firstOrNull,
        };
        if (chosen == null) {
          // This scene has no such seat; the scene list covers every kind.
          return;
        }
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final announcements = <String>[];
        tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<
          dynamic
        >(SystemChannels.accessibility, (message) async {
          if (message is Map && message['type'] == 'announce') {
            announcements.add((message['data'] as Map)['message'] as String);
          }
          return null;
        });
        addTearDown(
          () => tester.binding.defaultBinaryMessenger
              .setMockDecodedMessageHandler<dynamic>(
                SystemChannels.accessibility,
                null,
              ),
        );
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            home: Act0ShellPreviewScreenV1(
              initialPhase: Act0LessonPhaseV1.drill,
              showPlacementOnStart: false,
              debugHarnessEntry: Act0ShellDebugHarnessEntryV1(
                mode: Act0ControlledDemoCaptureModeV1.directState,
                surface: Act0ControlledDemoCaptureSurfaceV1.runnerDrill,
                worldId: row.w.worldId,
                lessonId: row.l.lessonId,
                taskId: id,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        List<SemanticsData> nodes() {
          final out = <SemanticsData>[];
          void visit(SemanticsNode n) {
            out.add(n.getSemanticsData());
            n.visitChildren((c) {
              visit(c);
              return true;
            });
          }

          visit(
            tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!,
          );
          return out;
        }

        String text(SemanticsData d) => '${d.label} / ${d.value}';
        SemanticsData seatNode(String seat) => tester
            .getSemantics(find.byKey(Key('act0_shell_seat_button_$seat')))
            .getSemanticsData();
        Set<String> cardLabels() => {
          for (final d in nodes())
            if (RegExp(r'\b(Ace|King|Queen|Jack|\d+) of ').hasMatch(d.label))
              d.label,
        };

        // ---- Before the answer.
        for (final s in seats) {
          final d = seatNode(s.id);
          expect(
            d.hasAction(SemanticsAction.tap),
            isTrue,
            reason: '${s.id} must be choosable${s.folded ? ' (folded)' : ''}',
          );
          expect(d.flagsCollection.isButton, isTrue, reason: s.id);
          expect(text(d), isNot(contains('seat to find')), reason: s.id);
          expect(text(d), isNot(contains('choice')), reason: s.id);
          if (s.folded) {
            expect('folded'.allMatches(text(d)).length, 1, reason: s.id);
          }
          expect('stack'.allMatches(text(d)).length, lessThanOrEqualTo(1));
          expect(
            find.byKey(Key('act0_shell_seat_tap_${s.id}')),
            findsOneWidget,
          );
        }
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                RegExp(
                  r'^act0_shell_seat_state_.*_targetFocus$',
                ).hasMatch((w.key as ValueKey<String>).value),
          ),
          findsNothing,
          reason: 'the right seat is not marked before the answer',
        );
        // A turn hint reads as a status, never as where to tap.
        for (final d in nodes().where((d) => text(d).contains('to act'))) {
          expect(text(d).toLowerCase(), isNot(contains('tap ')));
        }
        // Each seat's name/stack/folded is spoken in its own element only.
        for (final s in seats.where((s) => s.folded)) {
          final alone = nodes()
              .where(
                (d) =>
                    text(d).contains('folded') &&
                    d.label.contains('Select ${_name(seatNode(s.id))}'),
              )
              .length;
          expect(alone, 1, reason: '${s.id} folded spoken once');
        }
        final cardsBefore = cardLabels();
        expect(announcements, isEmpty);

        // ---- Real tap.
        final tap = find.byKey(Key('act0_shell_seat_tap_${chosen.id}'));
        await tester.ensureVisible(tap);
        await tester.tap(tap);
        await tester.pumpAndSettle();

        // ---- After the answer.
        final mark = chosen.correct ? 'right' : 'wrong';
        final stateName = chosen.correct
            ? 'confirmedSelected'
            : 'wrongSelected';
        expect(
          find.byKey(Key('act0_shell_seat_state_${chosen.id}_$stateName')),
          findsOneWidget,
          reason: 'the picked seat shows the result',
        );
        expect(
          find
                  .byKey(Key('act0_shell_seat_glyph_${chosen.id}_$mark'))
                  .evaluate()
                  .length +
              find
                  .byKey(Key('act0_shell_hero_answer_mark_${chosen.id}_$mark'))
                  .evaluate()
                  .length,
          1,
          reason: 'result carries a mark, not only a colour',
        );
        final spokenResult = chosen.correct
            ? RegExp(r'(?<!in)correct choice')
            : RegExp(r'incorrect choice');
        final all = nodes().map(text).toList();
        expect(
          all.where(spokenResult.hasMatch).length,
          1,
          reason: 'result is spoken once: $all',
        );
        expect(
          all
              .where(
                (t) => RegExp(
                  r'(?<!in)correct choice|incorrect choice',
                ).hasMatch(t),
              )
              .length,
          1,
          reason: 'only the picked seat carries a result',
        );
        for (final s in seats) {
          final d = seatNode(s.id);
          expect(
            d.hasAction(SemanticsAction.tap),
            isFalse,
            reason: '${s.id} no longer offers a tap',
          );
          expect(d.flagsCollection.isButton, isFalse, reason: s.id);
          expect(text(d), isNot(contains('can be chosen')), reason: s.id);
          expect(d.label, isNot(startsWith('Select ')), reason: s.id);
          expect(
            find.byKey(Key('act0_shell_seat_tap_${s.id}')),
            findsOneWidget,
            reason: 'hit area keeps its place',
          );
        }
        expect(cardLabels(), cardsBefore, reason: 'no card revealed or lost');
        expect(
          announcements.where((a) => a.contains('choice')).length,
          lessThanOrEqualTo(1),
        );
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  }
}

String _name(SemanticsData d) => d.label.replaceFirst('Select ', '');
