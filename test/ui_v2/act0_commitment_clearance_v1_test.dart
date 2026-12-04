import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_commitment_clearance_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_source_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_depth_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

import '../support/act0_source_choreography_test_wait_v1.dart';

/// C/V7 TABLE-01.COMPACT / TABLE-01.CHIPS: on the fallback table a bet must not
/// sit under the plate that is painted after it. One pixel-space rule moves a
/// chip only when a plate hides its amount; every other chip keeps its ring
/// spot.
void main() {
  setUpAll(() async {
    // Production-like metrics: the default test font is far wider than the app
    // font, so plate sizes would not mean anything without it.
    final configFile = File('.dart_tool/package_config.json').absolute;
    final config = jsonDecode(await configFile.readAsString()) as Map;
    final flutter = (config['packages'] as List).cast<Map>().singleWhere(
      (package) => package['name'] == 'flutter',
    );
    final sdk = Directory.fromUri(
      configFile.uri.resolve(flutter['rootUri'] as String),
    ).parent.parent;
    for (final family in ['Roboto', 'Act0CommitmentRoboto']) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
        final bytes = await File(
          '${sdk.path}/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
        ).readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }
  });

  group('pure rule', () {
    const seatIds = ['a', 'b', 'c', 'd', 'e', 'f'];
    const seats = <Offset>[
      Offset(0.47, 0.80),
      Offset(0.08, 0.69),
      Offset(0.08, 0.31),
      Offset(0.47, 0.06),
      Offset(0.86, 0.31),
      Offset(0.86, 0.69),
    ];
    const hero = [true, false, false, false, false, false];
    const markerLeft = [false, true, true, false, false, false];

    List<Act0SceneCommitmentAnchorV1> anchorsAt(List<Offset> points) => [
      for (var i = 0; i < points.length; i++)
        Act0SceneCommitmentAnchorV1(seatId: seatIds[i], anchor: points[i]),
    ];

    test('a chip whose amount is not hidden keeps its anchor exactly', () {
      // Every ring point is beside its plate, never under it.
      final ring = anchorsAt(const [
        Offset(0.70, 0.80),
        Offset(0.30, 0.69),
        Offset(0.30, 0.31),
        Offset(0.47, 0.30),
        Offset(0.64, 0.31),
        Offset(0.64, 0.69),
      ]);
      final out = act0ClearCommitmentAnchorsV1(
        anchors: ring,
        seatCentres: seats,
        heroFlags: hero,
        markerOnLeft: markerLeft,
        table: const Size(380, 330),
      );
      for (var i = 0; i < ring.length; i++) {
        expect(out.anchors[i].seatId, ring[i].seatId);
        expect(out.anchors[i].anchor, ring[i].anchor, reason: seatIds[i]);
      }
    });

    test('a chip under its own plate moves clear of that plate', () {
      const table = Size(262, 211);
      final ring = anchorsAt(const [
        Offset(0.68, 0.64),
        Offset(0.067, 0.55),
        Offset(0.087, 0.45),
        Offset(0.50, 0.255),
        // Sits on the plate of seat `e`.
        Offset(0.80, 0.34),
        Offset(0.84, 0.59),
      ]);
      final out = act0ClearCommitmentAnchorsV1(
        anchors: ring,
        seatCentres: seats,
        heroFlags: hero,
        markerOnLeft: markerLeft,
        table: table,
        inset: 10,
      );
      final plate = Rect.fromCenter(
        center: Offset(table.width * seats[4].dx, table.height * seats[4].dy),
        width: act0CommitmentSeatMaxV1.width,
        height: act0CommitmentSeatMaxV1.height,
      );
      final chip = Rect.fromCenter(
        center: Offset(
          table.width * out.anchors[4].anchor.dx,
          table.height * out.anchors[4].anchor.dy,
        ),
        width: act0CommitmentChipMaxV1.width,
        height: act0CommitmentChipMaxV1.height,
      );
      expect(out.anchors[4].anchor, isNot(ring[4].anchor));
      expect(chip.overlaps(plate), isFalse);
      expect(out.anchors[4].seatId, ring[4].seatId);
    });

    test('a chip whose only free spot is nearer a stranger is named', () {
      const table = Size(262, 211);
      final ring = anchorsAt(const [
        Offset(0.68, 0.64),
        Offset(0.30, 0.55),
        Offset(0.087, 0.45),
        Offset(0.50, 0.255),
        Offset(0.86, 0.34),
        Offset(0.84, 0.59),
      ]);
      final out = act0ClearCommitmentAnchorsV1(
        anchors: ring,
        seatCentres: seats,
        heroFlags: hero,
        markerOnLeft: markerLeft,
        table: table,
        inset: 10,
      );
      // Seats `b` and `c` are 38% of the table height apart on the left flank:
      // a chip for `b` cannot sit clear of `c` without being nearer `c`.
      expect(out.ownerLabelled, isNotEmpty);
      for (final id in out.ownerLabelled) {
        expect(seatIds, contains(id));
      }
    });

    test(
      'a hero chip above a card-less plate is named when a stranger is nearer',
      () {
        // The hero footprint includes the hole cards, which not every scene
        // draws. Without them ownership is read from the plate alone, so a chip
        // that floats above it, closer to the seat at its right, must carry the
        // hero's name; beside drawn cards it reads as the hero's anyway.
        const table = Size(262, 211);
        final ring = anchorsAt(const [
          Offset(0.63, 0.56),
          Offset(0.067, 0.55),
          Offset(0.087, 0.45),
          Offset(0.50, 0.255),
          Offset(0.80, 0.34),
          Offset(0.86, 0.45),
        ]);
        Act0ClearedCommitmentsV1 run({required bool cards}) =>
            act0ClearCommitmentAnchorsV1(
              anchors: ring,
              seatCentres: seats,
              heroFlags: hero,
              markerOnLeft: markerLeft,
              table: table,
              inset: 10,
              heroCardsShown: cards,
            );
        final out = run(cards: false);
        expect(
          out.anchors[0].anchor,
          ring[0].anchor,
          reason: 'the chip stays put',
        );
        expect(out.ownerLabelled, contains('a'));
        expect(run(cards: true).ownerLabelled, isNot(contains('a')));
      },
    );

    test('cards drawn above a plate hide a chip like the plate does', () {
      // A 393-wide fallback table (the revealed-cards turn scene): the chip of
      // the seat at the right sits at the bottom edge of its bare plate, so its
      // amount reads, but face-up cards make the column 74 high and cover it.
      const table = Size(321.5, 337.8);
      const centres = <Offset>[
        Offset(151.7, 286.3),
        Offset(42.2, 228.9),
        Offset(62.4, 112.0),
        Offset(154.7, 27.6),
        Offset(245.1, 112.0),
        Offset(262.4, 228.9),
      ];
      const bases = <Offset>[
        Offset(211.7, 214.6),
        Offset(46.4, 183.7),
        Offset(56.5, 154.0),
        Offset(161.0, 95.5),
        Offset(233.1, 133.5),
        Offset(251.8, 197.4),
      ];
      Offset frac(Offset o) => Offset(o.dx / table.width, o.dy / table.height);
      final ring = [
        for (var i = 0; i < 6; i++)
          Act0SceneCommitmentAnchorV1(
            seatId: seatIds[i],
            anchor: frac(bases[i]),
          ),
      ];
      Act0ClearedCommitmentsV1 run(Act0CommitmentSeatCardsV1 cards) =>
          act0ClearCommitmentAnchorsV1(
            anchors: ring,
            seatCentres: [for (final c in centres) frac(c)],
            heroFlags: hero,
            markerOnLeft: markerLeft,
            table: table,
            inset: 10,
            seatCards: [
              for (var i = 0; i < 6; i++)
                i == 4 ? cards : Act0CommitmentSeatCardsV1.none,
            ],
          );
      final bare = run(Act0CommitmentSeatCardsV1.none);
      expect(bare.anchors[4].anchor, ring[4].anchor);
      final revealed = run(Act0CommitmentSeatCardsV1.faceUp);
      expect(revealed.anchors[4].anchor, isNot(ring[4].anchor));
      final plate = Rect.fromCenter(
        center: centres[4],
        width: act0CommitmentSeatFaceUpTypicalV1.width,
        height: act0CommitmentSeatFaceUpTypicalV1.height,
      );
      final chip = Rect.fromCenter(
        center: Offset(
          table.width * revealed.anchors[4].anchor.dx,
          table.height * revealed.anchors[4].anchor.dy,
        ),
        width: act0CommitmentChipTypicalV1.width,
        height: act0CommitmentChipTypicalV1.height,
      );
      expect(chip.overlaps(plate), isFalse);
    });

    test('a chip on a dealt board card moves off it, and only then', () {
      // 393-wide fallback, river: the left blind's ring spot reaches the first
      // board card. Without a board the ring keeps its accepted spot.
      const table = Size(321.5, 337.8);
      const centres = <Offset>[
        Offset(151.7, 286.3),
        Offset(42.2, 228.9),
        Offset(62.4, 112.0),
        Offset(154.7, 27.6),
        Offset(245.1, 112.0),
        Offset(262.4, 228.9),
      ];
      const bases = <Offset>[
        Offset(211.7, 214.6),
        Offset(46.4, 183.7),
        Offset(56.5, 154.0),
        Offset(161.0, 95.5),
        Offset(233.1, 133.5),
        Offset(251.8, 197.4),
      ];
      Offset frac(Offset o) => Offset(o.dx / table.width, o.dy / table.height);
      final ring = [
        for (var i = 0; i < 6; i++)
          Act0SceneCommitmentAnchorV1(
            seatId: seatIds[i],
            anchor: frac(bases[i]),
          ),
      ];
      Act0ClearedCommitmentsV1 run(int board) => act0ClearCommitmentAnchorsV1(
        anchors: [ring[2]],
        seatCentres: [frac(centres[2])],
        heroFlags: const [false],
        markerOnLeft: const [true],
        table: table,
        inset: 10,
        boardCards: board,
      );
      expect(run(0).anchors.single.anchor, ring[2].anchor);
      final moved = run(5).anchors.single.anchor;
      expect(moved, isNot(ring[2].anchor));
      // The row is centred on the felt (the box less the rim), 170 px wide.
      final row = Rect.fromCenter(
        center: Offset(table.width / 2 - 10, table.height / 2 - 10),
        width: 170,
        height: 54,
      );
      final chip = Rect.fromCenter(
        center: Offset(table.width * moved.dx, table.height * moved.dy),
        width: act0CommitmentChipTypicalV1.width,
        height: act0CommitmentChipTypicalV1.height,
      );
      expect(chip.overlaps(row), isFalse);
    });

    test('the result does not depend on which seats hold a bet', () {
      // The function takes every seat, never a subset, so a chip cannot jump
      // when another seat bets or folds. Same input, same output.
      final ring = anchorsAt(const [
        Offset(0.68, 0.64),
        Offset(0.067, 0.55),
        Offset(0.087, 0.45),
        Offset(0.50, 0.255),
        Offset(0.80, 0.34),
        Offset(0.84, 0.59),
      ]);
      Act0ClearedCommitmentsV1 run() => act0ClearCommitmentAnchorsV1(
        anchors: ring,
        seatCentres: seats,
        heroFlags: hero,
        markerOnLeft: markerLeft,
        table: const Size(262, 211),
        inset: 10,
      );
      final a = run();
      final b = run();
      for (var i = 0; i < a.anchors.length; i++) {
        expect(a.anchors[i].anchor, b.anchors[i].anchor);
      }
      expect(a.ownerLabelled, b.ownerLabelled);
    });
  });

  group('real fallback frames', () {
    Future<(Act0LessonTaskV1, Act0RunnerStateV1)> pumpTask(
      WidgetTester tester,
      String taskId, {
      required double width,
      required double scale,
      Act0LessonPhaseV1 phase = Act0LessonPhaseV1.drill,
      String? selected,
      String? longAmount,
    }) async {
      final height = width >= 393
          ? 852.0
          : width >= 375
          ? 667.0
          : width >= 350
          ? 640.0
          : 568.0;
      tester.view.physicalSize = Size(width, height);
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
      for (final w in Act0ShellStateV1.authoredCatalog.worlds) {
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
      var source = task.runner;
      if (longAmount != null) {
        // Every bet on the table gets a long amount, e.g. a deep stack's raise.
        source = source.copyWith(
          table: source.table.copyWith(
            seats: [
              for (final s in source.table.seats)
                s.bet == null
                    ? s
                    : Act0SeatStateV1(
                        seatId: s.seatId,
                        seatLabel: s.seatLabel,
                        displayName: s.displayName,
                        isHero: s.isHero,
                        isDealerButton: s.isDealerButton,
                        isSmallBlind: s.isSmallBlind,
                        isBigBlind: s.isBigBlind,
                        blindAmountLabel: s.blindAmountLabel,
                        isActive: s.isActive,
                        isTarget: s.isTarget,
                        isInHand: s.isInHand,
                        isFolded: s.isFolded,
                        hasActed: s.hasActed,
                        isLastAggressor: s.isLastAggressor,
                        isOccupied: s.isOccupied,
                        stackLabel: s.stackLabel,
                        holeCards: s.holeCards,
                        cardsVisibleMode: s.cardsVisibleMode,
                        currentBetLabel: s.currentBetLabel,
                        bet: Act0SeatBetStateV1(
                          kind: s.bet!.kind,
                          label: s.bet!.label,
                          amountLabel: longAmount,
                        ),
                      ),
            ],
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: ThemeData(fontFamily: 'Act0CommitmentRoboto'),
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
      return (task, source);
    }

    /// Share of the chip's amount strip that a seat plate covers.
    Map<String, double> hiddenAmountShares(
      WidgetTester tester,
      Act0RunnerStateV1 source, {
      Set<String>? only,
    }) {
      final nodes = <String, Rect>{
        for (final s in source.table.seats)
          if (find
              .byKey(Key('act0_shell_seat_node_${s.seatId}'))
              .evaluate()
              .isNotEmpty)
            s.seatId: tester.getRect(
              find.byKey(Key('act0_shell_seat_node_${s.seatId}')),
            ),
      };
      final shares = <String, double>{};
      for (final s in source.table.seats) {
        if (only != null && !only.contains(s.seatId)) continue;
        final f = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
        if (f.evaluate().isEmpty) continue;
        final chip = tester.getRect(f);
        final amount = Rect.fromLTRB(
          chip.left,
          chip.top + chip.height * (1 - act0CommitmentAmountShareV1),
          chip.right,
          chip.bottom,
        );
        var worst = 0.0;
        nodes.forEach((_, r) {
          final i = amount.intersect(r);
          if (i.width > 0 && i.height > 0) {
            worst =
                worst < (i.width * i.height) / (amount.width * amount.height)
                ? (i.width * i.height) / (amount.width * amount.height)
                : worst;
          }
        });
        shares[s.seatId] = worst;
      }
      return shares;
    }

    /// Plays the whole choreography in 50 ms steps and calls [check] with the
    /// chips that have stood still for longer than the longest flight, so the
    /// frames are the ones after the animation stops. Returns how many resting
    /// chips were checked.
    Future<int> walkRestingChips(
      WidgetTester tester,
      Act0RunnerStateV1 source,
      void Function(Set<String> resting, int ms) check,
    ) async {
      final plan = act0TableChoreographyPlanForTableV1(source.table);
      final total = 160 + (plan?.beats.length ?? 0) * 520 + 2000;
      final last = <String, Rect>{};
      final since = <String, int>{};
      var checked = 0;
      for (var t = 50; t <= total; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        final resting = <String>{};
        for (final s in source.table.seats) {
          final f = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
          if (f.evaluate().isEmpty) {
            last.remove(s.seatId);
            since.remove(s.seatId);
            continue;
          }
          final r = tester.getRect(f);
          if (last[s.seatId] == r) {
            if (t - since[s.seatId]! >= 500) resting.add(s.seatId);
          } else {
            last[s.seatId] = r;
            since[s.seatId] = t;
          }
        }
        if (resting.isNotEmpty) {
          check(resting, t);
          checked += resting.length;
        }
      }
      return checked;
    }

    /// Seats whose chip sits nearer another seat's plate and says nothing
    /// about its owner.
    List<String> unnamedStrangers(
      WidgetTester tester,
      Act0RunnerStateV1 source, {
      Set<String>? only,
    }) {
      double gap(Rect a, Rect b) {
        final dx = a.left > b.right
            ? a.left - b.right
            : b.left > a.right
            ? b.left - a.right
            : 0.0;
        final dy = a.top > b.bottom
            ? a.top - b.bottom
            : b.top > a.bottom
            ? b.top - a.bottom
            : 0.0;
        return Offset(dx, dy).distance;
      }

      final nodes = <String, Rect>{
        for (final s in source.table.seats)
          if (find
              .byKey(Key('act0_shell_seat_node_${s.seatId}'))
              .evaluate()
              .isNotEmpty)
            s.seatId: tester.getRect(
              find.byKey(Key('act0_shell_seat_node_${s.seatId}')),
            ),
      };
      final out = <String>[];
      for (final s in source.table.seats) {
        if (only != null && !only.contains(s.seatId)) continue;
        final f = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
        if (f.evaluate().isEmpty || nodes[s.seatId] == null) continue;
        final chip = tester.getRect(f);
        // A chip carries its owner's name: a blind label or the seat tag.
        final named = find
            .descendant(of: f, matching: find.byType(Text))
            .evaluate()
            .any((e) {
              final t = (e.widget as Text).data ?? '';
              return t == s.seatLabel || t.startsWith('${s.seatLabel} ');
            });
        if (named) continue;
        final own = gap(chip, nodes[s.seatId]!);
        final nearestStranger = nodes.entries
            .where((e) => e.key != s.seatId)
            .map((e) => gap(chip, e.value))
            .fold<double>(double.infinity, (a, b) => a < b ? a : b);
        if (own > nearestStranger) out.add(s.seatId);
      }
      return out;
    }

    for (final width in const [375.0, 350.0, 320.0]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets(
          'actions_fold_drill · no amount is hidden by a plate, every beat · '
          '${width.toInt()} x$scale',
          (tester) async {
            final (_, source) = await pumpTask(
              tester,
              'actions_fold_drill',
              width: width,
              scale: scale,
            );
            final checked = await walkRestingChips(tester, source, (
              resting,
              ms,
            ) {
              expect(
                unnamedStrangers(tester, source, only: resting),
                isEmpty,
                reason: 'a chip reads as a neighbour\'s at ${ms}ms',
              );
              hiddenAmountShares(tester, source, only: resting).forEach((
                seat,
                share,
              ) {
                expect(
                  share,
                  lessThan(act0CommitmentHiddenShareV1),
                  reason:
                      '$seat chip amount is ${(share * 100).round()}% under a '
                      'plate at ${ms}ms',
                );
              });
            });
            expect(
              checked,
              greaterThan(100),
              reason: 'resting chips were measured',
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    for (final width in const [375.0, 350.0, 320.0]) {
      testWidgets(
        'actions_fold_drill · HJ 2 BB after the animation clears HJ plate · '
        '${width.toInt()}',
        (tester) async {
          final (_, source) = await pumpTask(
            tester,
            'actions_fold_drill',
            width: width,
            scale: 1.3,
          );
          await pumpSourceChoreographyToDecisionV1(tester, source.table);
          await tester.pump(const Duration(seconds: 2));
          final chip = tester.getRect(
            find.byKey(const Key('act0_shell_bet_chip_owner_hj')),
          );
          final plate = tester.getRect(
            find.byKey(const Key('act0_shell_seat_node_hj')),
          );
          expect(find.text('2 BB'), findsWidgets);
          expect(chip.overlaps(plate), isFalse);
        },
      );
    }

    testWidgets('the footprints used by the rule bound the real render', (
      tester,
    ) async {
      final (_, source) = await pumpTask(
        tester,
        'actions_fold_drill',
        width: 375,
        scale: 1.3,
      );
      final plan = act0TableChoreographyPlanForTableV1(source.table)!;
      var seatsSeen = 0;
      var chipsSeen = 0;
      for (var beat = 0; beat <= plan.beats.length + 1; beat++) {
        await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 700));
        for (final s in source.table.seats) {
          final node = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
          if (node.evaluate().isNotEmpty) {
            seatsSeen++;
            final size = tester.getSize(node);
            final max = s.isHero || s.seatId == source.table.heroSeatId
                ? act0CommitmentHeroMaxV1
                : act0CommitmentSeatMaxV1;
            expect(size.width, lessThanOrEqualTo(max.width), reason: s.seatId);
            expect(
              size.height,
              lessThanOrEqualTo(max.height),
              reason: s.seatId,
            );
          }
          final chip = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
          if (chip.evaluate().isNotEmpty) {
            chipsSeen++;
            final size = tester.getSize(chip);
            expect(
              size.width,
              lessThanOrEqualTo(act0CommitmentChipMaxV1.width),
              reason: '${s.seatId} chip',
            );
            expect(
              size.height,
              lessThanOrEqualTo(act0CommitmentChipMaxV1.height),
              reason: '${s.seatId} chip',
            );
          }
        }
      }
      expect(seatsSeen, greaterThan(20));
      expect(chipsSeen, greaterThan(10));
    });

    for (final scale in const [1.0, 1.3]) {
      testWidgets('a 393 fallback table keeps every chip legible · x$scale', (
        tester,
      ) async {
        // w4_value_purpose is not certified for the registered table at 393,
        // so it renders on the same fallback path.
        final (_, source) = await pumpTask(
          tester,
          'w4_value_purpose',
          width: 393,
          scale: scale,
        );
        final checked = await walkRestingChips(tester, source, (resting, ms) {
          expect(unnamedStrangers(tester, source, only: resting), isEmpty);
          hiddenAmountShares(tester, source, only: resting).forEach((
            seat,
            share,
          ) {
            expect(
              share,
              lessThan(act0CommitmentHiddenShareV1),
              reason: '$seat at ${ms}ms',
            );
          });
        });
        expect(checked, greaterThan(50));
      });
    }

    // On the wider fallback tables the bet used to land under the opponent's
    // cards: face up in the turn scene, face down in the blind-versus-blind one.
    for (final (taskId, width) in const [
      ('w10_outs_and_turn_price', 393.0),
      ('w10_outs_and_turn_price', 430.0),
      ('w3_play_from_blinds_small_blind_fold', 393.0),
      ('w3_play_from_blinds_small_blind_fold', 430.0),
    ]) {
      testWidgets('$taskId · no amount is hidden by the opponent\'s cards · '
          '${width.toInt()}', (tester) async {
        final (_, source) = await pumpTask(
          tester,
          taskId,
          width: width,
          scale: 1.0,
        );
        final checked = await walkRestingChips(tester, source, (resting, ms) {
          hiddenAmountShares(tester, source, only: resting).forEach((
            seat,
            share,
          ) {
            expect(
              share,
              lessThan(act0CommitmentHiddenShareV1),
              reason: '$seat amount hidden at ${ms}ms',
            );
          });
        });
        expect(checked, greaterThan(0), reason: 'resting chips were measured');
      });
    }

    // Unlike scenes: four more chips at once, the dealer button beside a bet,
    // revealed cards, a long amount; each on the three compact widths, on the
    // frames after the chip stops and on the frames while it flies.
    for (final (taskId, longAmount) in const [
      ('blinds_last_actor', null),
      // The hero's all-in chip floats above its plate, nearer a neighbour.
      ('what_poker_is_all_in_meaning', null),
      ('what_poker_is_side_pot_intro', null),
      ('what_poker_is_side_pot_eligibility', null),
      ('w10_outs_and_turn_price', null),
      ('w4_cheap_price_marginal_call', null),
      ('actions_fold_drill', '112.5 BB'),
    ]) {
      for (final width in const [375.0, 350.0, 320.0]) {
        testWidgets(
          '$taskId${longAmount == null ? '' : ' (long amount)'} · bets stay '
          'readable, owned and clear of the dealer button · ${width.toInt()}',
          (tester) async {
            final (_, source) = await pumpTask(
              tester,
              taskId,
              width: width,
              scale: 1.3,
              longAmount: longAmount,
            );
            final dealer = find.byKey(
              const Key('act0_shell_wave1_dealer_marker'),
            );
            final checked = await walkRestingChips(tester, source, (
              resting,
              ms,
            ) {
              expect(
                unnamedStrangers(tester, source, only: resting),
                isEmpty,
                reason: 'a chip reads as a neighbour\'s at ${ms}ms',
              );
              hiddenAmountShares(tester, source, only: resting).forEach((
                seat,
                share,
              ) {
                expect(
                  share,
                  lessThan(act0CommitmentHiddenShareV1),
                  reason: '$seat amount hidden at ${ms}ms',
                );
              });
              if (dealer.evaluate().isNotEmpty) {
                final d = tester.getRect(dealer.first);
                for (final seat in resting) {
                  final c = tester.getRect(
                    find.byKey(Key('act0_shell_bet_chip_owner_$seat')),
                  );
                  final i = c.intersect(d);
                  expect(
                    i.width > 0 && i.height > 0
                        ? i.width * i.height / (c.width * c.height)
                        : 0.0,
                    lessThan(0.1),
                    reason: '$seat chip under the dealer button at ${ms}ms',
                  );
                }
              }
            });
            expect(checked, greaterThan(20));
          },
        );
      }
    }

    testWidgets('a chip in flight never lands its amount under a stranger', (
      tester,
    ) async {
      final (_, source) = await pumpTask(
        tester,
        'actions_fold_drill',
        width: 320,
        scale: 1.3,
      );
      final plan = act0TableChoreographyPlanForTableV1(source.table)!;
      final last = <String, Rect>{};
      var flying = 0;
      for (var t = 50; t <= 160 + plan.beats.length * 520; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        for (final s in source.table.seats) {
          final f = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
          if (f.evaluate().isEmpty) {
            last.remove(s.seatId);
            continue;
          }
          final r = tester.getRect(f);
          if (last[s.seatId] != null && last[s.seatId] != r) {
            flying++;
            // The first frames start on the owner's own plate; once a chip has
            // left it, no stranger's plate may cover most of the amount.
            final amount = Rect.fromLTRB(
              r.left,
              r.top + r.height * (1 - act0CommitmentAmountShareV1),
              r.right,
              r.bottom,
            );
            for (final other in source.table.seats) {
              if (other.seatId == s.seatId) continue;
              final node = find.byKey(
                Key('act0_shell_seat_node_${other.seatId}'),
              );
              if (node.evaluate().isEmpty) continue;
              final i = amount.intersect(tester.getRect(node));
              final share = i.width > 0 && i.height > 0
                  ? i.width * i.height / (amount.width * amount.height)
                  : 0.0;
              expect(
                share,
                lessThan(act0CommitmentHiddenShareV1),
                reason: '${s.seatId} amount under ${other.seatId} in flight',
              );
            }
          }
          last[s.seatId] = r;
        }
      }
      expect(flying, greaterThan(5), reason: 'flight frames were sampled');
      expect(tester.takeException(), isNull);
    });

    // The mode is one decision per attempt: the same table renderer must carry
    // the question, the explanation and the answer, and each fallback cause is
    // exercised on its own.
    final registered = find.byKey(const Key('act0_f7_registered_scene'));

    testWidgets(
      'guard rejection: the fallback is chosen by the geometry check',
      (tester) async {
        final (task, source) = await pumpTask(
          tester,
          'w4_value_purpose',
          width: 393,
          scale: 1.3,
        );
        expect(registered, findsNothing);
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(393, 759),
                textScaler: TextScaler.linear(1.3),
              ),
              child: Builder(
                builder: (c) {
                  context = c;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        final reason = act0MasterTableRejectionReasonV1(
          context,
          const Size(393, 759),
          Act0F7SceneSourceV1.fromRunner(
            runner: source,
            taskFamily: task.resolvedTaskFamily,
            scenarioKey: 'guard|${task.taskId}',
          ),
        );
        expect(reason, contains('overlap'), reason: '$reason');
      },
    );

    for (final (taskId, expectRegistered) in const [
      ('actions_fold_drill', true),
      ('w4_value_purpose', false),
    ]) {
      testWidgets(
        '$taskId keeps one mode across question and explanation · 393',
        (tester) async {
          final seen = <bool>[];
          for (final phase in const [
            Act0LessonPhaseV1.drill,
            Act0LessonPhaseV1.review,
          ]) {
            final (_, source) = await pumpTask(
              tester,
              taskId,
              width: 393,
              scale: 1.3,
              phase: phase,
              selected: phase == Act0LessonPhaseV1.review ? null : null,
            );
            await tester.pump(const Duration(seconds: 1));
            seen.add(registered.evaluate().isNotEmpty);
            expect(source.options, isNotEmpty);
          }
          expect(seen, [expectRegistered, expectRegistered]);
        },
      );
    }
  });
}
