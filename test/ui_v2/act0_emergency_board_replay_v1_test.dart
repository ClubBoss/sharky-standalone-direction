import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

/// C/V7 TABLE-02.BOARD / TABLE-01.STACKS / TABLE-01.TURN-STATE on the table
/// inside the lesson runner: for dense deals (question, explanation) and for
/// every beat of the choreography Replay of four unlike deals, the board never
/// shows a card the source has not dealt, no plate covers a card's rank/suit
/// corner, no stack amount sits under a board card, plate or its own tags, the
/// pot pill stays off the board, stacks do not move between beats, there is at
/// most one turn tag and never on a folded seat. Exceptions fail the test.
/// The authored choreography only runs preflop -> flop (no Turn/River frames);
/// the Flop -> Turn -> River Replay is the Replay screen, covered separately.
void main() {
  setUpAll(() async {
    final configFile = File('.dart_tool/package_config.json').absolute;
    final config = jsonDecode(await configFile.readAsString()) as Map;
    final flutter = (config['packages'] as List).cast<Map>().singleWhere(
      (package) => package['name'] == 'flutter',
    );
    final sdk = Directory.fromUri(
      configFile.uri.resolve(flutter['rootUri'] as String),
    ).parent.parent;
    for (final family in ['Act0VisualSweep', 'Roboto']) {
      final loader = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
        final bytes = await File(
          '${sdk.path}/bin/cache/artifacts/material_fonts/Roboto-$w.ttf',
        ).readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }
  });

  // Dense deals (question -> review: the W10-W12 deals have no choreography
  // plan, so no Replay) plus four unlike deals whose Replay runs Flop -> Turn ->
  // River with pot and bets (W4 sizing/bluff lines and the early fold drill).
  const scenes = <String>[
    'w10_outs_and_turn_price',
    'w11_y5d_two_pot_call',
    'w12_cur04b_two_ranges_one_call',
    'w12_cur04b_call_after_loss',
    'actions_fold_drill',
    'w4_value_purpose',
    'w4_bluff_pressure',
    'w4_half_pot_bet',
  ];
  final sizes = [
    ('393', const Size(393, 852), 1.0),
    ('430', const Size(430, 932), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
  ];
  double area(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  for (final (label, size, scale) in sizes) {
    testWidgets(
      'choreography frames stay steady and readable $label',
      (tester) async {
        final out = <String>[];
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.runAsync(() async {
          await Act0F7SceneGateV1.masterTableStore.warmUp();
          await Act0F7SceneGateV1.premiumStore.warmUp();
        });
        var frames = 0;
        var replayFrames = 0;
        for (final id in scenes) {
          late Act0LessonTaskV1 task;
          late Act0WorldCardV1 world;
          late Act0LessonCardV1 lesson;
          for (final wd in Act0ShellStateV1.authoredCatalog.worlds) {
            for (final l in wd.lessons) {
              for (final t in l.taskList) {
                if (t.taskId == id) {
                  task = t;
                  world = wd;
                  lesson = l;
                }
              }
            }
          }
          final source = task.runner;
          final plan = source.table.autoPlayHistory
              ? act0TableChoreographyPlanForTableV1(source.table)
              : null;
          final variants = <(String, Act0TableStateV1, Act0LessonPhaseV1)>[
            (
              'question',
              source.table.copyWith(autoPlayHistory: false),
              Act0LessonPhaseV1.drill,
            ),
            (
              'review',
              source.table.copyWith(autoPlayHistory: false),
              Act0LessonPhaseV1.review,
            ),
            if (plan != null)
              for (var i = -1; i < plan.beats.length; i++)
                (
                  'replay$i',
                  () {
                    final frame = act0TableChoreographyFrameAfterBeatV1(
                      plan,
                      i,
                    );
                    return act0TableForChoreographyFrameV1(
                      source.table,
                      frame,
                      showDecisionSeatDetails: false,
                    ).copyWith(
                      autoPlayHistory: false,
                      activeSeatId: frame.focusSeatId,
                    );
                  }(),
                  Act0LessonPhaseV1.drill,
                ),
          ];
          Map<String, Rect>? prevStacks;
          for (final (name, tbl, phase) in variants) {
            await tester.pumpWidget(
              MaterialApp(
                locale: const Locale('en'),
                theme: ThemeData(fontFamily: 'Act0VisualSweep'),
                home: Scaffold(
                  body: SafeArea(
                    child: Act0LessonRunnerShellV1(
                      runner: source.copyWith(
                        table: tbl,
                        phase: phase,
                        teachingStepIndex: source.teachingSteps.length,
                      ),
                      worldNumber: world.worldNumber,
                      selectedWorldId: world.worldId,
                      selectedLessonId: lesson.lessonId,
                      selectedTaskId: id,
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
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pump(const Duration(milliseconds: 2500));
            final tag = '$label $id $name';
            final thrown = tester.takeException();
            if (thrown != null) out.add('$tag threw $thrown');
            frames++;
            if (name.startsWith('replay')) replayFrames++;

            final board = <Rect>[];
            for (var i = 0; i < tbl.boardCards.length; i++) {
              final f = find.byKey(Key('act0_shell_card_board_$i'));
              if (f.evaluate().isEmpty) {
                out.add('$tag board$i missing');
                continue;
              }
              board.add(tester.getRect(f));
            }
            // Never a card the source has not dealt.
            final extra = find.byKey(
              Key('act0_shell_card_board_${tbl.boardCards.length}'),
            );
            if (extra.evaluate().isNotEmpty) out.add('$tag future board card');

            // Nothing painted later covers a card's rank/suit corner.
            final plates = <String, Rect>{};
            for (final s in tbl.seats) {
              final f = find.byKey(Key('act0_shell_seat_identity_${s.seatId}'));
              if (f.evaluate().isNotEmpty && !s.isHero) {
                plates[s.seatId] = tester.getRect(f.first);
              }
            }
            for (var i = 0; i < board.length; i++) {
              final sym = Rect.fromLTWH(
                board[i].left,
                board[i].top,
                board[i].width * 0.55,
                board[i].height * 0.5,
              );
              plates.forEach((sid, p) {
                if (area(sym, p) / (sym.width * sym.height) > 0.03) {
                  out.add('$tag plate:$sid over symbol of board$i');
                }
              });
            }
            // Pot pill and the board do not overlap.
            final pot = find.byKey(
              const Key('act0_shell_wave1_pot_priority_stat'),
            );
            if (pot.evaluate().isNotEmpty) {
              final pr = tester.getRect(pot.first);
              for (var i = 0; i < board.length; i++) {
                if (area(pr, board[i]) > 2) out.add('$tag pot over board$i');
              }
            }
            // Stack amounts: every seated stack is drawn, none under a tag,
            // board card or another plate; the turn tag does not replace it.
            final stacks = <String, Rect>{};
            for (final s in tbl.seats) {
              final label0 = (s.stackLabel ?? '').trim();
              if (label0.isEmpty || !s.isOccupied) continue;
              final node = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
              if (node.evaluate().isEmpty) continue;
              final text = find.descendant(
                of: node,
                matching: find.text(label0),
              );
              if (text.evaluate().isEmpty) {
                out.add('$tag ${s.seatId} stack "$label0" not drawn');
                continue;
              }
              final r = tester.getRect(text.first);
              stacks[s.seatId] = r;
              for (var i = 0; i < board.length; i++) {
                final under = area(r, board[i]);
                if (under > 1) out.add('$tag ${s.seatId} stack under board$i');
              }
              plates.forEach((sid, p) {
                if (sid != s.seatId && area(r, p) > 1) {
                  out.add('$tag ${s.seatId} stack under plate:$sid');
                }
              });
              final cluster = find.byKey(
                Key('act0_shell_marker_cluster_${s.seatId}'),
              );
              if (cluster.evaluate().isNotEmpty &&
                  area(r, tester.getRect(cluster.first)) > 1) {
                out.add('$tag ${s.seatId} stack under its own tags');
              }
            }
            // Turn state: at most one turn tag, never on a folded seat, and the
            // tagged seat keeps its stack on screen.
            final tagged = [
              for (final s in tbl.seats)
                if (find
                    .byKey(Key('act0_shell_seat_turn_tag_${s.seatId}'))
                    .evaluate()
                    .isNotEmpty)
                  s,
            ];
            if (tagged.length > 1) out.add('$tag ${tagged.length} turn tags');
            for (final s in tagged) {
              if (s.isFolded || !s.isInHand) {
                out.add('$tag turn tag on folded ${s.seatId}');
              }
            }
            // Steady frame to frame: seats and stacks do not move.
            if (prevStacks != null) {
              stacks.forEach((sid, r) {
                final p = prevStacks?[sid];
                if (p != null && (r.center - p.center).distance > 0.5) {
                  out.add('$tag $sid stack moved ${(r.center - p.center)}');
                }
              });
            }
            prevStacks = stacks;
          }
        }
        expect(frames, greaterThan(20));
        expect(replayFrames, greaterThan(10));
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}
