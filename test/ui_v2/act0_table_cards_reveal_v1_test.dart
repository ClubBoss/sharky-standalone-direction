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

/// C/V7 TABLE-01.CARDS / TABLE-02.REVEAL: every card the table draws is the
/// card the source state holds (rank, suit, owner), a hidden card is never
/// drawn face up, no board card is drawn before its street, and nothing the
/// table lays over a card (dealer button, role tags, bet chip) hides it, in the
/// question, in the explanation and in the Replay frames (which never open an
/// opponent's hand), on the dense W10/W11 scenes and a dissimilar river deal.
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

  const scenes = <String>[
    'w10_outs_and_turn_price',
    'w11_y5d_two_pot_call',
    'w12_cur04b_call_after_loss',
    'w12_cur04b_two_ranges_one_call',
  ];
  // (label, size, text scale, compact). Compact is the safety floor: it must
  // keep every card readable but may let a chip touch a hole card's edge.
  final sizes = [
    ('393', const Size(393, 852), 1.0, false),
    ('430', const Size(430, 932), 1.0, false),
    ('375x1.3', const Size(375, 812), 1.3, true),
  ];

  String suit(String s) {
    switch (s.trim().toLowerCase()) {
      case 's':
      case 'spades':
        return '♠';
      case 'h':
      case 'hearts':
        return '♥';
      case 'd':
      case 'diamonds':
        return '♦';
      case 'c':
      case 'clubs':
        return '♣';
      default:
        return s;
    }
  }

  double area(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  for (final (label, size, scale, compact) in sizes) {
    testWidgets('cards and reveal $label', (tester) async {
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
      var checked = 0;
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
            for (final i in <int>{
              -1,
              plan.beats.length ~/ 2,
              plan.beats.length - 1,
            })
              (
                'replay$i',
                () {
                  final frame = act0TableChoreographyFrameAfterBeatV1(plan, i);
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
          final thrown = tester.takeException();
          final tag = '$label $id $name';
          if (thrown != null) out.add('$tag threw $thrown');

          // Source state -> drawn cards (rank, suit, owner).
          final cards = <String, Rect>{};
          void expectCard(String key, Act0CardStateV1 c) {
            final f = find.byKey(Key('act0_shell_card_$key'));
            if (f.evaluate().isEmpty) {
              out.add('$tag missing $key ${c.label}');
              return;
            }
            final texts = [
              for (final t
                  in find
                      .descendant(of: f, matching: find.byType(Text))
                      .evaluate())
                (t.widget as Text).data ?? '',
            ];
            if (!texts.contains(c.rank) &&
                !texts.contains(c.rank.toUpperCase())) {
              out.add('$tag $key rank want ${c.rank} got $texts');
            }
            if (!texts.contains(suit(c.suit))) {
              out.add('$tag $key suit want ${suit(c.suit)} got $texts');
            }
            cards[key] = tester.getRect(f.first);
          }

          for (var i = 0; i < tbl.heroCards.length; i++) {
            expectCard('hero_$i', tbl.heroCards[i]);
          }
          for (final s in tbl.seats) {
            if (s.isHero) continue;
            final shows =
                s.isOccupied &&
                s.isInHand &&
                !s.isFolded &&
                s.cardsVisibleMode == Act0CardsVisibleModeV1.faceUp;
            for (var i = 0; i < s.holeCards.length; i++) {
              if (shows) {
                expectCard('${s.seatId}_$i', s.holeCards[i]);
              } else if (find
                  .byKey(Key('act0_shell_card_${s.seatId}_$i'))
                  .evaluate()
                  .isNotEmpty) {
                out.add('$tag hidden card ${s.seatId}_$i drawn face up');
              }
            }
          }
          for (var i = 0; i < tbl.boardCards.length; i++) {
            expectCard('board_$i', tbl.boardCards[i]);
          }
          if (find
              .byKey(Key('act0_shell_card_board_${tbl.boardCards.length}'))
              .evaluate()
              .isNotEmpty) {
            out.add('$tag board card ${tbl.boardCards.length} drawn early');
          }
          // Replay never opens an opponent's hand.
          if (name.startsWith('replay')) {
            for (final s in tbl.seats.where((s) => !s.isHero)) {
              if (find
                  .byKey(Key('act0_shell_card_${s.seatId}_0'))
                  .evaluate()
                  .isNotEmpty) {
                out.add('$tag replay shows ${s.seatId} hole card');
              }
            }
          }

          // What the table lays over a card.
          final markers = <String, Rect>{};
          final dealer = find.byKey(
            const Key('act0_shell_wave1_dealer_marker'),
          );
          for (var i = 0; i < dealer.evaluate().length; i++) {
            markers['dealer$i'] = tester.getRect(dealer.at(i));
          }
          for (final s in tbl.seats) {
            final cluster = find.byKey(
              Key('act0_shell_marker_cluster_${s.seatId}'),
            );
            for (var i = 0; i < cluster.evaluate().length; i++) {
              markers['tags:${s.seatId}'] = tester.getRect(cluster.at(i));
            }
          }
          final chips = <String, Rect>{};
          for (final s in tbl.seats) {
            final c = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
            if (c.evaluate().isNotEmpty) {
              chips['chip:${s.seatId}'] = tester.getRect(c.first);
            }
          }
          cards.forEach((cardKey, r) {
            checked++;
            markers.forEach((mk, mr) {
              // Two square pixels is rounding; anything more is a tag on a card.
              if (area(r, mr) > 2) out.add('$tag $mk covers $cardKey');
            });
            chips.forEach((ck, cr) {
              final share = area(r, cr) / (r.width * r.height);
              final limit = cardKey.startsWith('board_')
                  ? 0.0
                  : (compact ? 0.08 : 0.04);
              // Over the limit is allowed only when it is the chip's padding
              // that sits behind the card: the amount text itself must be
              // clear of the card (the card paints over the chip).
              var amountClear = false;
              if (share > limit + 0.002) {
                final seat = tbl.seats.firstWhere(
                  (x) => 'chip:${x.seatId}' == ck,
                );
                final txt = find.descendant(
                  of: find.byKey(
                    Key('act0_shell_bet_chip_owner_${seat.seatId}'),
                  ),
                  matching: find.text(seat.bet?.amountLabel ?? '\u0000'),
                );
                amountClear =
                    txt.evaluate().isNotEmpty &&
                    area(r, tester.getRect(txt.first)) <= 1;
              }
              if (share > limit + 0.002 && !amountClear) {
                out.add(
                  '$tag $ck covers $cardKey ${(share * 100).toStringAsFixed(1)}%',
                );
              }
            });
          });
        }
      }
      expect(checked, greaterThan(50));
      expect(out, isEmpty, reason: out.join('\n'));
    });
  }
}
