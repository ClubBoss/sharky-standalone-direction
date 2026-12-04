import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

/// C/V7 TABLE-01 dealer button on the main R58 table. The puck used to sit on
/// the upper flanks where the far seat's chips are drawn, covering the owner
/// tag of a bet or a blind. One geometric rule now places it beside its own
/// plate on a spot no chip, card or neighbour's plate can occupy; the spot
/// depends on the table geometry only, so it never moves within a hand.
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
    for (final family in ['Roboto', 'Act0DealerRoboto']) {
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

  group('puck placement (pure geometry)', () {
    const viewports = [
      Size(350, 640),
      Size(375, 635),
      Size(393, 759),
      Size(430, 820),
    ];

    TableGeometryV1 geometryFor(Size viewport) => TableGeometryV1.registered(
      act0R58MasterTableProfileV1.register(viewport),
    );

    Rect box(Offset center, Size size) =>
        Rect.fromCenter(center: center, width: size.width, height: size.height);

    test('every slot is clear of every chip, plate and card it can meet', () {
      for (final viewport in viewports) {
        final g = geometryFor(viewport);
        Offset px(Offset n) =>
            Offset(n.dx * viewport.width, n.dy * viewport.height);
        for (var slot = 0; slot < 6; slot++) {
          final puck = box(g.dealerCenter(slot), act0R58DealerSizeV1);
          expect(
            (Offset.zero & viewport).deflate(2).contains(puck.topLeft) &&
                (Offset.zero & viewport).deflate(2).contains(puck.bottomRight),
            isTrue,
            reason: '$viewport slot $slot inside the viewport',
          );
          final blockers = <String, Rect>{
            for (var j = 0; j < 6; j++) ...{
              if (j != slot)
                'plate$j': box(px(g.seatIdentityPoint(j)), act0R58PlateSizeV1),
              'bet$j': box(g.map(g.betAnchors[j]), act0R58ActionChipSizeV1),
            },
            for (final e in act0R58UpperBlindPostAnchorsV1.entries)
              'blind${e.key}': box(g.map(e.value), act0R58ChipSizeV1),
            'farSb': box(
              g.map(act0R58FarSmallBlindPostAnchorV1),
              act0R58ChipSizeV1,
            ),
            'farBb': box(
              g.map(act0R58FarBigBlindPostAnchorV1),
              act0R58ChipSizeV1,
            ),
            'farRevealed': box(
              g.map(act0R58FarRevealedBetAnchorV1),
              act0R58ActionChipSizeV1,
            ),
          };
          blockers.forEach((name, rect) {
            expect(
              puck.overlaps(rect),
              isFalse,
              reason: '$viewport slot $slot puck vs $name',
            );
          });
        }
      }
    });

    test('the puck stays beside its own plate, nearer it than any other', () {
      for (final viewport in viewports) {
        final g = geometryFor(viewport);
        Offset px(Offset n) =>
            Offset(n.dx * viewport.width, n.dy * viewport.height);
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

        for (var slot = 0; slot < 6; slot++) {
          final puck = box(g.dealerCenter(slot), act0R58DealerSizeV1);
          final plates = [
            for (var j = 0; j < 6; j++)
              box(px(g.seatIdentityPoint(j)), act0R58PlateSizeV1),
          ];
          final own = gap(puck, plates[slot]);
          if (slot == 2 || slot == 4) {
            // The moved pucks hug their plate; the others keep the registered
            // anchor, whatever its distance.
            expect(own, lessThanOrEqualTo(2), reason: '$viewport slot $slot');
          }
          for (var j = 0; j < 6; j++) {
            if (j != slot) {
              expect(gap(puck, plates[j]), greaterThan(own));
            }
          }
        }
      }
    });

    test('only the slots whose registered spot is taken move', () {
      for (final viewport in viewports) {
        final g = geometryFor(viewport);
        final moved = [
          for (var slot = 0; slot < 6; slot++)
            if ((g.dealerCenter(slot) - g.map(g.dealerAnchors[slot])).distance >
                0.01)
              slot,
        ];
        expect(moved, [2, 4], reason: '$viewport');
      }
    });

    test('off the master table the registered anchor is used as is', () {
      final g = TableGeometryV1.preview(
        viewport: const Size(393, 759),
        seatCount: 6,
      );
      for (var slot = 0; slot < 6; slot++) {
        expect(g.dealerCenter(slot), g.map(g.dealerAnchors[slot]));
      }
    });
  });

  group('real R58 frames', () {
    const scenes = [
      'w4_price_find_bettor',
      'w9_m_ratio_red_zone',
      'w11_checkpoint_review',
      'w11_multiway_top_pair_fold',
      'w11_trigger_small_price_continue',
      'w12_cur04b_both_opponents',
      'w12_river_price_call',
      'positions_utg',
      'positions_cutoff',
      'blinds_last_actor',
    ];
    const sizes = [
      (Size(375, 812), 1.3),
      (Size(393, 852), 1.0),
      (Size(430, 932), 1.0),
    ];

    double area(Rect a, Rect b) {
      final i = a.intersect(b);
      return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
    }

    for (final (size, scale) in sizes) {
      testWidgets('the puck never covers a chip, plate or label, and never '
          'moves, at ${size.width.round()} x$scale', (tester) async {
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
        var checkedFrames = 0;
        for (final id in scenes) {
          late Act0LessonTaskV1 task;
          late Act0WorldCardV1 world;
          late Act0LessonCardV1 lesson;
          for (final w in Act0ShellStateV1.authoredCatalog.worlds) {
            for (final l in w.lessons) {
              for (final t in l.taskList) {
                if (t.taskId == id) {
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
              theme: ThemeData(fontFamily: 'Act0DealerRoboto'),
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
          final beats =
              act0TableChoreographyPlanForTableV1(source.table)?.beats.length ??
              0;
          final rects = <Rect>{};
          for (var step = 0; step <= beats + 1; step++) {
            await tester.pump(Duration(milliseconds: step == 0 ? 200 : 700));
            if (step == beats + 1) {
              await tester.pump(const Duration(seconds: 2));
            }
            tester.takeException();
            if (find
                .byKey(const Key('act0_f7_dealer_anchor_utg'))
                .evaluate()
                .isEmpty) {
              break; // fallback table in this scene/width: not the R58 path
            }
            final dealer = find.byKey(
              const Key('act0_shell_wave1_dealer_marker'),
            );
            if (dealer.evaluate().isEmpty) continue;
            final puck = tester.getRect(dealer.first);
            rects.add(puck);
            checkedFrames++;
            final owner = source.table.seats.firstWhere(
              (s) => s.isDealerButton,
            );
            for (final seat in source.table.seats) {
              final node = find.byKey(
                Key('act0_shell_seat_node_${seat.seatId}'),
              );
              if (seat.seatId != owner.seatId && node.evaluate().isNotEmpty) {
                expect(
                  area(puck, tester.getRect(node)),
                  0,
                  reason:
                      '$id ${size.width} step $step: puck on ${seat.seatId}',
                );
              }
              final chip = find.byKey(
                Key('act0_shell_bet_chip_owner_${seat.seatId}'),
              );
              if (chip.evaluate().isNotEmpty) {
                expect(
                  area(puck, tester.getRect(chip)),
                  0,
                  reason:
                      '$id ${size.width} step $step: puck on chip ${seat.seatId}',
                );
              }
            }
          }
          expect(
            rects.length <= 1,
            isTrue,
            reason: '$id ${size.width}: puck moved between beats: $rects',
          );
        }
        expect(checkedFrames, greaterThan(0));
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  });
}
