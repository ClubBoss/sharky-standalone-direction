import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_home_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_table_choreography_contract_v1.dart';

/// C/V7 M-V7.TABLE-TRUTH / TABLE-01.TURN-STATE / TABLE-01.STACKS: what the
/// table draws agrees with the choreography frame it was given (who owns a
/// chip, its action and amount, board size, street, pot, card backs), at
/// every beat of every animated catalog scene, and a screen reader gets the
/// same facts as one line per seat and per chip.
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
  final ids = [
    for (final wd in Act0ShellStateV1.authoredCatalog.worlds)
      for (final l in wd.lessons)
        for (final t in l.taskList)
          if (t.runner.table.seats.length >= 2 &&
              !t.runner.hideTable &&
              t.runner.table.autoPlayHistory &&
              act0TableChoreographyPlanForTableV1(t.runner.table) != null)
            t.taskId,
  ];
  final sizes = [
    ('375', Size(375, 812), 1.3),
    ('393', Size(393, 852), 1.0),
    ('430', Size(430, 932), 1.0),
  ];
  for (final (w, size, scale) in sizes) {
    testWidgets('frame truth $w x$scale', (tester) async {
      final out = <String>[];
      final sem = tester.ensureSemantics();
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
      for (final id in ids) {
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
        final plan = act0TableChoreographyPlanForTableV1(source.table)!;
        for (var i = -1; i < plan.beats.length; i++) {
          final frame = act0TableChoreographyFrameAfterBeatV1(plan, i);
          final tbl = act0TableForChoreographyFrameV1(
            source.table,
            frame,
          ).copyWith(autoPlayHistory: false, activeSeatId: frame.focusSeatId);
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              theme: ThemeData(fontFamily: 'Act0VisualSweep'),
              home: Scaffold(
                body: SafeArea(
                  child: Act0LessonRunnerShellV1(
                    runner: source.copyWith(
                      table: tbl,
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
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 2500));
          expect(tester.takeException(), isNull, reason: '$w $id frame $i');
          final mode =
              find
                  .byKey(const Key('act0_f7_dealer_anchor_utg'))
                  .evaluate()
                  .isNotEmpty
              ? 'r58'
              : 'fb';
          final tag = '$w $id f$i $mode';
          // chips
          final expectedChips = {
            for (final s in tbl.seats)
              if (s.bet != null && !s.isFolded) s.seatId,
          };
          final foundChips = {
            for (final s in tbl.seats)
              if (find
                  .byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'))
                  .evaluate()
                  .isNotEmpty)
                s.seatId,
          };
          if (expectedChips.difference(foundChips).isNotEmpty)
            out.add(
              '$tag CHIP_MISSING ${expectedChips.difference(foundChips)}',
            );
          if (foundChips.difference(expectedChips).isNotEmpty)
            out.add('$tag CHIP_EXTRA ${foundChips.difference(expectedChips)}');
          for (final s in tbl.seats) {
            final f = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
            if (f.evaluate().isEmpty || s.bet == null) continue;
            final texts = [
              for (final t
                  in find
                      .descendant(of: f, matching: find.byType(Text))
                      .evaluate())
                (t.widget as Text).data ?? '',
            ].join('|');
            if (!texts.contains(s.bet!.amountLabel))
              out.add(
                '$tag CHIP_AMOUNT ${s.seatId} want "${s.bet!.amountLabel}" got "$texts"',
              );
            final others = [
              for (final o in tbl.seats)
                if (o.seatId != s.seatId) o.seatLabel,
            ];
            for (final o in others) {
              if (texts.split('|').contains(o))
                out.add('$tag CHIP_WRONG_OWNER ${s.seatId} shows $o');
            }
          }
          // board
          final nBoard =
              find.byKey(const Key('act0_shell_board_card')).evaluate().length +
              find
                  .byWidgetPredicate(
                    (wd) =>
                        wd.key is ValueKey<String> &&
                        (wd.key as ValueKey<String>).value.startsWith(
                          'act0_shell_card_board',
                        ),
                  )
                  .evaluate()
                  .length;
          if (nBoard != tbl.boardCards.length)
            out.add('$tag BOARD want ${tbl.boardCards.length} got $nBoard');
          // street + pot
          final streetUp = tbl.streetLabel.toUpperCase();
          if (find
                  .textContaining(streetUp, findRichText: true)
                  .evaluate()
                  .isEmpty &&
              find
                  .textContaining(tbl.streetLabel, findRichText: true)
                  .evaluate()
                  .isEmpty)
            out.add('$tag STREET missing "${tbl.streetLabel}"');
          if (tbl.potLabel.isNotEmpty &&
              find.textContaining(tbl.potLabel).evaluate().isEmpty)
            out.add('$tag POT missing "${tbl.potLabel}"');
          // face-down backs
          final wantBacks = tbl.seats
              .where(
                (s) =>
                    !s.isHero &&
                    s.isOccupied &&
                    s.isInHand &&
                    !s.isFolded &&
                    s.cardsVisibleMode == Act0CardsVisibleModeV1.faceDown &&
                    s.holeCards.isNotEmpty,
              )
              .length;
          final backs = find
              .byKey(const Key('act0_shell_face_down_card'))
              .evaluate()
              .length;
          if (backs != wantBacks && backs != wantBacks * 2)
            out.add('$tag BACKS want $wantBacks seats got $backs');
          // spoken facts
          final labels = <String>[];
          void walk(SemanticsNode n) {
            if (n.label.isNotEmpty) labels.add(n.label);
            if (n.value.isNotEmpty) labels.add(n.value);
            n.visitChildren((c) {
              walk(c);
              return true;
            });
          }

          walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
          for (final s in tbl.seats.where((s) => s.isOccupied)) {
            final stack = (s.stackLabel ?? '').trim();
            final line = labels
                .where(
                  (l) => l.startsWith(s.seatLabel) || l.contains(s.seatLabel),
                )
                .where((l) => stack.isEmpty || l.contains('stack $stack'))
                .toList();
            if (stack.isNotEmpty && line.isEmpty && !s.isHero)
              out.add('$tag SPOKEN_STACK ${s.seatId} "$stack"');
            if (s.isFolded &&
                !labels.any(
                  (l) => l.contains(s.seatLabel) && l.contains('folded'),
                ))
              out.add('$tag SPOKEN_FOLDED ${s.seatId}');
            if (s.isActive &&
                !s.isFolded &&
                !labels.any(
                  (l) => l.contains(s.seatLabel) && l.contains('to act'),
                ))
              out.add('$tag SPOKEN_TURN ${s.seatId}');
            final b = s.bet;
            if (b != null &&
                !s.isFolded &&
                !labels.any(
                  (l) =>
                      l.startsWith('${s.seatLabel}, ') &&
                      l.contains(b.amountLabel) &&
                      !l.contains('stack'),
                ))
              out.add('$tag SPOKEN_CHIP ${s.seatId} ${b.amountLabel}');
          }
        }
      }
      sem.dispose();
      expect(out, isEmpty, reason: out.take(25).join('\n'));
    }, timeout: const Timeout(Duration(minutes: 30)));
  }
}
