import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_source_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

/// C/V7 TABLE-01 whose-bet on the main R58 table: a far seat's chip (a posted
/// blind on the flank, or a bet in the bet lane) can sit beside a neighbour's
/// plate and say only `0.5 BB` / `Bet 5 BB`. One rule, measured on plate boxes,
/// names the owner there (and only there), without a taller chip, without
/// moving any anchor and without changing the layout guard's verdict.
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
    for (final family in ['Roboto', 'Act0FarBlindRoboto']) {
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

  Act0LessonTaskV1 taskOf(String id) {
    for (final world in Act0ShellStateV1.authoredCatalog.worlds) {
      for (final lesson in world.lessons) {
        for (final task in lesson.taskList) {
          if (task.taskId == id) return task;
        }
      }
    }
    throw StateError('no task $id');
  }

  /// Seats in the order the table paints them: the hero first, then around
  /// the table (the same rotation the renderer applies to a full six-max).
  List<Act0SeatStateV1> visualOrder(Act0TableStateV1 table) {
    const canonical = ['UTG', 'HJ', 'CO', 'BTN', 'SB', 'BB'];
    final byLabel = {for (final s in table.seats) s.seatLabel.toUpperCase(): s};
    final hero = table.seats.firstWhere((s) => s.isHero).seatLabel;
    final start = canonical.indexOf(hero.toUpperCase());
    return [
      for (var i = 0; i < canonical.length; i++)
        byLabel[canonical[(start + i) % canonical.length]]!,
    ];
  }

  group('pure rule', () {
    final geometry = TableGeometryV1.registered(
      act0R58MasterTableProfileV1.register(const Size(393, 759)),
    );

    Set<String> named(String taskId) {
      final seats = visualOrder(taskOf(taskId).runner.table);
      return act0R58AmbiguousChipSeatsV1(
        geometry: geometry,
        seats: seats,
        chipAnchors: [
          for (var i = 0; i < seats.length; i++)
            geometry.commitmentPoint(
              i,
              farRevealedHeadsUp: false,
              bet: seats[i].bet,
              isSmallBlindSeat: seats[i].isSmallBlind,
            ),
        ],
        bets: [for (final s in seats) s.bet],
      );
    }

    test('a far small blind beside the neighbour\'s plate names SB', () {
      // positions_utg: SB is the far seat, its chip sits beside BTN's plate.
      expect(named('positions_utg'), {'sb'});
    });

    test('a far big blind beside the neighbour\'s plate names BB only', () {
      // blinds_missing_post_amount: BB is the far seat, UTG is next to it;
      // SB (upper flank) keeps its own chip beside its own plate.
      expect(named('blinds_missing_post_amount'), {'bb'});
    });

    test('a far bet beside the neighbour\'s plate names its owner', () {
      // what_poker_is_side_pot_eligibility: BB is the far seat, its `Bet 5 BB`
      // sits against the folded UTG's plate. The other chip (BTN's call, by
      // its own plate) stays plain.
      expect(named('what_poker_is_side_pot_eligibility'), {'bb'});
    });

    test(
      'the hero\'s own bet that sits by a stranger\'s plate names the hero',
      () {
        // w4_protection_guided_raise_read: hero CO's `Bet 3 BB` sits by HJ.
        expect(named('w4_protection_guided_raise_read'), {'bb', 'co'});
      },
    );

    test('a table with no commitments asks for no names', () {
      final seats = visualOrder(taskOf('positions_utg').runner.table);
      expect(
        act0R58AmbiguousChipSeatsV1(
          geometry: geometry,
          seats: seats,
          chipAnchors: [for (final _ in seats) const Offset(.5, .5)],
          bets: [for (final _ in seats) null],
        ),
        isEmpty,
      );
    });
  });

  group('real frames', () {
    Size viewFor(double width) => Size(
      width,
      width >= 430
          ? 932
          : width >= 393
          ? 852
          : 812,
    );

    Future<(Act0LessonTaskV1, Act0RunnerStateV1)> pumpTask(
      WidgetTester tester,
      String taskId, {
      required double width,
      double scale = 1.0,
      Duration settle = const Duration(seconds: 5),
    }) async {
      tester.view.physicalSize = viewFor(width);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.runAsync(() async {
        await Act0F7SceneGateV1.masterTableStore.warmUp();
        await Act0F7SceneGateV1.premiumStore.warmUp();
      });
      final world = Act0ShellStateV1.authoredCatalog.worlds.firstWhere(
        (w) => w.lessons.any((l) => l.taskList.any((t) => t.taskId == taskId)),
      );
      final lesson = world.lessons.firstWhere(
        (l) => l.taskList.any((t) => t.taskId == taskId),
      );
      final task = taskOf(taskId);
      final source = task.runner;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: ThemeData(fontFamily: 'Act0FarBlindRoboto'),
          home: Scaffold(
            body: SafeArea(
              child: Act0LessonRunnerShellV1(
                runner: source.copyWith(
                  phase: Act0LessonPhaseV1.drill,
                  teachingStepIndex: source.teachingSteps.length,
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
      await tester.pump(settle);
      tester.takeException();
      tester.takeException();
      return (task, source);
    }

    bool isR58(WidgetTester tester) => find
        .byKey(const Key('act0_f7_dealer_anchor_utg'))
        .evaluate()
        .isNotEmpty;

    Finder chipOf(String seatId) =>
        find.byKey(Key('act0_shell_bet_chip_owner_$seatId'));

    Finder ownerTag(String seatId) => find.descendant(
      of: chipOf(seatId),
      matching: find.byKey(const Key('act0_shell_bet_chip_owner_label')),
    );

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

    testWidgets(
      'positions_utg · the far small blind says SB, not a bare 0.5 BB',
      (tester) async {
        await pumpTask(tester, 'positions_utg', width: 393);
        expect(isR58(tester), isTrue);
        expect(ownerTag('sb'), findsOneWidget);
        expect(
          tester.widget<Text>(ownerTag('sb')).data,
          'SB',
          reason: 'a blind carries the seat name alone',
        );
        expect(
          find.descendant(of: chipOf('sb'), matching: find.text('0.5 BB')),
          findsOneWidget,
          reason: 'the amount stays on the chip',
        );
        // The big blind sits by its own plate and stays plain.
        expect(ownerTag('bb'), findsNothing);
      },
    );

    testWidgets(
      'blinds_missing_post_amount · the far big blind says BB, the small blind stays plain',
      (tester) async {
        await pumpTask(tester, 'blinds_missing_post_amount', width: 393);
        expect(isR58(tester), isTrue);
        expect(tester.widget<Text>(ownerTag('bb')).data, 'BB');
        expect(ownerTag('sb'), findsNothing);
      },
    );

    testWidgets(
      'what_poker_is_side_pot_eligibility · the far bet says BB, its action and amount stay',
      (tester) async {
        await pumpTask(
          tester,
          'what_poker_is_side_pot_eligibility',
          width: 393,
        );
        expect(isR58(tester), isTrue);
        expect(tester.widget<Text>(ownerTag('bb')).data, 'BB');
        for (final text in const ['Bet', '5 BB']) {
          expect(
            find.descendant(of: chipOf('bb'), matching: find.text(text)),
            findsOneWidget,
            reason: 'the chip still shows $text',
          );
        }
        // BTN's call sits by its own plate: plain, and no taller than the
        // named chip (the name took the icon's place).
        expect(ownerTag('btn'), findsNothing);
        expect(
          tester.getRect(chipOf('bb')).height,
          lessThanOrEqualTo(tester.getRect(chipOf('btn')).height + 0.5),
        );
      },
    );

    testWidgets('a named blind is no taller than a plain one', (tester) async {
      await pumpTask(tester, 'positions_utg', width: 393);
      final named = tester.getRect(chipOf('sb'));
      final plain = tester.getRect(chipOf('bb'));
      expect(
        named.height,
        lessThanOrEqualTo(plain.height + 0.5),
        reason:
            'the tag replaces the stack icon, so the layout guard\'s '
            'unnamed blind box still bounds the chip',
      );
      expect(named.width, lessThan(40));
    });

    testWidgets(
      'a named chip keeps its name and its place through the choreography',
      (tester) async {
        // Replay re-runs the same beats: the name depends only on the seat's own
        // chip anchor, so it never flips and the chip never jumps once it landed.
        final ids = <String>[];
        for (final world in Act0ShellStateV1.authoredCatalog.worlds) {
          for (final lesson in world.lessons) {
            for (final task in lesson.taskList) {
              final table = task.runner.table;
              if (table.seats.isNotEmpty &&
                  table.autoPlayHistory &&
                  act0TableChoreographyPlanForTableV1(table) != null) {
                ids.add(task.taskId);
              }
            }
          }
        }
        var namedSeries = 0, scenes = 0;
        for (final id in ids) {
          final (_, source) = await pumpTask(
            tester,
            id,
            width: 393,
            settle: const Duration(milliseconds: 100),
          );
          if (find
              .byKey(const Key('act0_f7_dealer_anchor_utg'))
              .evaluate()
              .isEmpty) {
            continue;
          }
          scenes++;
          final plan = act0TableChoreographyPlanForTableV1(source.table)!;
          final history = <String, List<(bool, Offset)>>{};
          for (var beat = 0; beat <= plan.beats.length + 1; beat++) {
            await tester.pump(const Duration(milliseconds: 700));
            tester.takeException();
            for (final seat in source.table.seats) {
              final chip = find.byKey(
                Key('act0_shell_bet_chip_owner_${seat.seatId}'),
              );
              if (chip.evaluate().isEmpty) continue;
              final label = find.descendant(
                of: chip,
                matching: find.byKey(
                  const Key('act0_shell_bet_chip_owner_label'),
                ),
              );
              final bet = find
                  .descendant(of: chip, matching: find.byType(Container))
                  .first;
              final key =
                  '${seat.seatId}|${(tester.widget<Container>(bet).key as Key)}';
              history.putIfAbsent(key, () => []).add((
                label.evaluate().isNotEmpty,
                tester.getRect(chip).center,
              ));
            }
          }
          for (final entry in history.entries) {
            final series = entry.value;
            if (series.any((e) => e.$1)) namedSeries++;
            expect(
              series.map((e) => e.$1).toSet().length,
              1,
              reason: '$id ${entry.key}: the name never flips between beats',
            );
            // Two samples to land; after that a named chip does not move. (A
            // few unnamed chips are moved by the choreography itself.)
            final isNamed = series.any((e) => e.$1);
            for (var i = 3; isNamed && i < series.length; i++) {
              expect(
                (series[i].$2 - series[i - 1].$2).distance,
                lessThan(2),
                reason: '$id ${entry.key}: no jump at sample $i',
              );
            }
          }
        }
        expect(scenes, greaterThan(10));
        expect(namedSeries, greaterThan(5));
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );

    // Every chip on the shipped R58 tables: named exactly when it is measured
    // nearer a stranger's plate than its own. 375 runs at the large text size.
    for (final (width, scale) in const [
      (375.0, 1.3),
      (393.0, 1.0),
      (430.0, 1.0),
    ]) {
      testWidgets('every R58 chip is named iff it reads as a neighbour\'s '
          '· ${width.toInt()}', (tester) async {
        final ids = <String>[];
        for (final world in Act0ShellStateV1.authoredCatalog.worlds) {
          for (final lesson in world.lessons) {
            for (final task in lesson.taskList) {
              final table = task.runner.table;
              if (table.seats.any((s) => s.bet != null && !s.isFolded)) {
                ids.add(task.taskId);
              }
            }
          }
        }
        var chips = 0, namedChips = 0, r58Tasks = 0, actionChips = 0;
        for (final id in ids) {
          final (_, source) = await pumpTask(
            tester,
            id,
            width: width,
            scale: scale,
          );
          if (!isR58(tester)) continue;
          r58Tasks++;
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
          for (final s in source.table.seats) {
            if (s.bet == null ||
                s.isFolded ||
                chipOf(s.seatId).evaluate().isEmpty ||
                nodes[s.seatId] == null) {
              continue;
            }
            chips++;
            final chip = tester.getRect(chipOf(s.seatId));
            final own = gap(chip, nodes[s.seatId]!);
            final strangers = nodes.entries
                .where((e) => e.key != s.seatId)
                .map((e) => gap(chip, e.value))
                .reduce((a, b) => a < b ? a : b);
            final reads = own > strangers - 0.5;
            final isNamed = ownerTag(s.seatId).evaluate().isNotEmpty;
            if (isNamed) namedChips++;
            if (isNamed && s.bet!.kind != Act0SeatBetKindV1.post) actionChips++;
            expect(
              isNamed,
              reads,
              reason:
                  '$id ${s.seatId} at ${width.toInt()}: own=$own strangers=$strangers',
            );
          }
        }
        expect(r58Tasks, greaterThan(50));
        expect(chips, greaterThan(100));
        expect(namedChips, greaterThan(40));
        expect(actionChips, greaterThan(20));
      }, timeout: const Timeout(Duration(minutes: 10)));
    }
  });

  testWidgets('naming a chip does not change which tables the guard admits', (
    tester,
  ) async {
    // The guard reads the same rule; a named blind has the unnamed box height
    // and its tag is narrower than its amount, so no table that was admitted
    // is rejected (the registration floor tests give the absolute numbers).
    final tables = <(String, Act0TableStateV1)>[];
    for (final world in Act0ShellStateV1.sample.worlds) {
      for (final lesson in world.lessons) {
        for (final task in lesson.taskList) {
          final table = task.runner.table;
          if (!task.runner.hideTable &&
              table.seats.length == 6 &&
              table.seats.every((s) => s.isOccupied) &&
              table.seats.any((s) => s.bet != null)) {
            tables.add((task.taskId, table));
          }
        }
      }
    }
    expect(tables.length, 266);
    for (final (size, scale) in const [
      (Size(393, 759), 1.0),
      (Size(375, 635), 1.3),
      (Size(430, 820), 1.0),
    ]) {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(scale),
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
      var admitted = 0;
      for (final (id, table) in tables) {
        final reason = act0MasterTableRejectionReasonV1(
          context,
          size,
          Act0F7SceneSourceV1(scenarioKey: id, tables: {'decision': table}),
        );
        if (reason == null) admitted++;
      }
      // Counts of the bet-bearing six-max tables the guard admitted before any
      // chip was ever named (measured on the unmodified guard and chip).
      expect(admitted, switch (size.width.toInt()) {
        393 => 235,
        375 => 220,
        _ => 246,
      }, reason: '${size.width.toInt()}@$scale of ${tables.length}');
    }
  });
}
