import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_commitment_clearance_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

/// The scene gate paints the registered art only once it has decoded. This file
/// never warms the art store (the store is process-wide and every test file runs
/// in its own process), so each frame below is what a missing or undecodable
/// asset shows: the original fallback table. Its bets must read exactly as they
/// do when the fallback is chosen for any other reason (compact viewport or a
/// geometry rejection, see act0_commitment_clearance_v1_test.dart).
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

  // One width on purpose: the store decodes in the background and is warm
  // for any test after the first, so only the first test in this process is a
  // faithful 'art missing'. 430 takes the same path as 393 when art is absent.
  for (final width in const [393.0]) {
    testWidgets(
      'art missing: actions_fold_drill shows every amount on the fallback · '
      '${width.toInt()}',
      (tester) async {
        tester.view.physicalSize = Size(
          width,
          width >= 393
              ? 852
              : width >= 375
              ? 667
              : 568,
        );
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        late Act0LessonTaskV1 task;
        late Act0WorldCardV1 world;
        late Act0LessonCardV1 lesson;
        for (final w in Act0ShellStateV1.authoredCatalog.worlds) {
          for (final l in w.lessons) {
            for (final t in l.taskList) {
              if (t.taskId == 'actions_fold_drill') {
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
                    phase: Act0LessonPhaseV1.drill,
                    teachingStepIndex: source.teachingSteps.length,
                  ),
                  worldNumber: world.worldNumber,
                  selectedWorldId: world.worldId,
                  selectedLessonId: lesson.lessonId,
                  selectedTaskId: task.taskId,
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
        expect(
          find.byKey(const Key('act0_f7_registered_scene')),
          findsNothing,
          reason: 'no decoded art, so no registered scene',
        );
        final plan = act0TableChoreographyPlanForTableV1(source.table)!;
        var measured = 0;
        final last = <String, Rect>{};
        final since = <String, int>{};
        final total = 160 + plan.beats.length * 520 + 2000;
        for (var t = 50; t <= total; t += 50) {
          await tester.pump(const Duration(milliseconds: 50));
          for (final seat in source.table.seats) {
            final chip = find.byKey(
              Key('act0_shell_bet_chip_owner_${seat.seatId}'),
            );
            if (chip.evaluate().isEmpty) {
              last.remove(seat.seatId);
              continue;
            }
            final rect = tester.getRect(chip);
            if (last[seat.seatId] != rect) {
              last[seat.seatId] = rect;
              since[seat.seatId] = t;
              continue;
            }
            // Only a chip that has stopped flying.
            if (t - since[seat.seatId]! < 500) continue;
            measured++;
            final amount = Rect.fromLTRB(
              rect.left,
              rect.top + rect.height * (1 - act0CommitmentAmountShareV1),
              rect.right,
              rect.bottom,
            );
            for (final other in source.table.seats) {
              final node = find.byKey(
                Key('act0_shell_seat_node_${other.seatId}'),
              );
              if (node.evaluate().isEmpty) continue;
              final overlap = amount.intersect(tester.getRect(node));
              final share = overlap.width > 0 && overlap.height > 0
                  ? overlap.width *
                        overlap.height /
                        (amount.width * amount.height)
                  : 0.0;
              expect(
                share,
                lessThan(act0CommitmentHiddenShareV1),
                reason: '${seat.seatId} amount under ${other.seatId} at ${t}ms',
              );
            }
          }
        }
        expect(
          measured,
          greaterThan(100),
          reason: 'resting chips were measured',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
