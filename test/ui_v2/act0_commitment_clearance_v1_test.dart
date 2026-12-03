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
        expect(out[i].seatId, ring[i].seatId);
        expect(out[i].anchor, ring[i].anchor, reason: seatIds[i]);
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
          table.width * out[4].anchor.dx,
          table.height * out[4].anchor.dy,
        ),
        width: act0CommitmentChipMaxV1.width,
        height: act0CommitmentChipMaxV1.height,
      );
      expect(out[4].anchor, isNot(ring[4].anchor));
      expect(chip.overlaps(plate), isFalse);
      expect(out[4].seatId, ring[4].seatId);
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
      List<Act0SceneCommitmentAnchorV1> run() => act0ClearCommitmentAnchorsV1(
        anchors: ring,
        seatCentres: seats,
        heroFlags: hero,
        markerOnLeft: markerLeft,
        table: const Size(262, 211),
        inset: 10,
      );
      final a = run();
      final b = run();
      for (var i = 0; i < a.length; i++) {
        expect(a[i].anchor, b[i].anchor);
      }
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
      // Reduced motion draws a chip straight at its resting spot, so every
      // frame below measures where the chip lives, not where it is flying.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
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
      final source = task.runner;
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
      Act0RunnerStateV1 source,
    ) {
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
            final plan = act0TableChoreographyPlanForTableV1(source.table)!;
            var checked = 0;
            for (var beat = 0; beat <= plan.beats.length + 1; beat++) {
              await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 700));
              hiddenAmountShares(tester, source).forEach((seat, share) {
                checked++;
                expect(
                  share,
                  lessThan(act0CommitmentHiddenShareV1),
                  reason:
                      '$seat chip amount is ${(share * 100).round()}% under a '
                      'plate at beat $beat',
                );
              });
            }
            expect(checked, greaterThan(20), reason: 'chips were measured');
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
        final plan = act0TableChoreographyPlanForTableV1(source.table)!;
        for (var beat = 0; beat <= plan.beats.length + 1; beat++) {
          await tester.pump(Duration(milliseconds: beat == 0 ? 160 : 700));
          hiddenAmountShares(tester, source).forEach((seat, share) {
            expect(
              share,
              lessThan(act0CommitmentHiddenShareV1),
              reason: '$seat at beat $beat',
            );
          });
        }
      });
    }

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
