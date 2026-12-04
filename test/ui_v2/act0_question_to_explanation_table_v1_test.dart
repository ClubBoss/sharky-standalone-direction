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

/// C/V7 TABLE-02.REVEAL / seat states: question -> explanation keeps the same
/// table. Hero, every seat and every board card stay where they were (the table
/// does not jump when the answer arrives), no board card or villain face shows
/// that the question did not show. (Seat taps after an answer live in the
/// seat answer-state tests; they need the parent's real selection state.)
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
          if (t.runner.table.seats.length >= 2 && !t.runner.hideTable) t.taskId,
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

  /// True when [a] is painted after [b]: they diverge under a common parent
  /// whose children paint in order.
  bool paintsAfter(Element a, Element b) {
    List<Element> chain(Element e) {
      final l = <Element>[e];
      e.visitAncestorElements((x) {
        l.add(x);
        return true;
      });
      return l.reversed.toList();
    }

    final ca = chain(a);
    final cb = chain(b);
    var i = 0;
    while (i < ca.length && i < cb.length && ca[i] == cb[i]) {
      i++;
    }
    if (i == 0 || i >= ca.length || i >= cb.length) return false;
    final kids = <Element>[];
    ca[i - 1].visitChildren(kids.add);
    return kids.indexOf(ca[i]) > kids.indexOf(cb[i]);
  }

  for (final (label, size, scale) in sizes) {
    testWidgets(
      'question to explanation keeps the table $label',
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
        var checkedCards = 0;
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
          final tbl = source.table.copyWith(autoPlayHistory: false);
          Future<Map<String, Rect>> frame(Act0LessonPhaseV1 phase) async {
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
            if (thrown != null) out.add('$label $id $phase threw $thrown');
            final r = <String, Rect>{};
            for (final s in tbl.seats) {
              final n = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
              if (n.evaluate().isNotEmpty)
                r['seat:${s.seatId}'] = tester.getRect(n.first);
            }
            for (var i = 0; i < 5; i++) {
              final f = find.byKey(Key('act0_shell_card_board_$i'));
              if (f.evaluate().isNotEmpty)
                r['board$i'] = tester.getRect(f.first);
            }
            for (final s in tbl.seats) {
              for (var i = 0; i < 2; i++) {
                final f = find.byKey(Key('act0_shell_card_${s.seatId}_$i'));
                if (f.evaluate().isNotEmpty)
                  r['card:${s.seatId}_$i'] = tester.getRect(f.first);
              }
            }
            return r;
          }

          final q = await frame(Act0LessonPhaseV1.drill);
          final a = await frame(Act0LessonPhaseV1.review);
          checkedCards += q.length;
          // Where the table stands in the same view must not change.
          for (final k in q.keys) {
            final b = a[k];
            if (b == null) {
              out.add('$label $id $k vanished in review');
              continue;
            }
            final shift = (b.topLeft - q[k]!.topLeft).distance;
            final grown =
                (b.size.width - q[k]!.size.width).abs() +
                (b.size.height - q[k]!.size.height).abs();
            if ((shift > 1 || grown > 1) &&
                !(_knownBoardDrop.contains(id) &&
                    k.startsWith('board') &&
                    shift <= 5 &&
                    grown <= 1)) {
              out.add(
                '$label $id $k moved ${shift.toStringAsFixed(1)} px, resized ${grown.toStringAsFixed(1)} px',
              );
            }
          }
          // Nothing the question hid is shown early, nothing new appears.
          for (final k in a.keys) {
            if ((k.startsWith('board') || k.startsWith('card:')) &&
                !q.containsKey(k)) {
              out.add('$label $id $k appears only in review');
            }
          }
          for (var i = tbl.boardCards.length; i < 5; i++) {
            if (q.containsKey('board$i'))
              out.add('$label $id board$i shown beyond the dealt board');
          }
        }
        expect(checkedCards, greaterThan(200));
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}

/// Measured, not closed. Isolated: the centre signal above the street label is
/// "Decision spot" (one line, 9 px) in the question and "Made hand or draw?"
/// (two lines, 18 px) in the explanation, so the status cluster grows by 9 px
/// and the centred column drops the board 4.5 px. Every other element keeps its
/// height. Fixing it in layout would reserve two lines in every table's centre
/// column (moves all boards); fixing it in content means shortening the
/// authored label. Both are outside this change (PR #1018).
const _knownBoardDrop = <String>{
  'flush_draws_w5_made_hand_vs_flush_draw_transfer',
};
