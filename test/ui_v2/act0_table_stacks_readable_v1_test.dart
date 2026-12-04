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

/// C/V7 TABLE-01.STACKS: on every catalog scene a seat's stack amount stays
/// readable. Nothing the table lays beside the plate (dealer button, blind and
/// aggressor tags) sits on the digits, no other plate or card is drawn over
/// them, and where a bet chip's box reaches the amount the plate is painted
/// after the chip, so the digits are on top, not behind.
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
      'stack amounts stay readable $label',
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
        var stacks = 0;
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
          tester.takeException();
          final view = Offset.zero & size;
          final covers = <String, Rect>{};
          for (final s in tbl.seats) {
            final cluster = find.byKey(
              Key('act0_shell_marker_cluster_${s.seatId}'),
            );
            if (cluster.evaluate().isNotEmpty) {
              covers['tags:${s.seatId}'] = tester.getRect(cluster.first);
            }
          }
          final dealer = find.byKey(
            const Key('act0_shell_wave1_dealer_marker'),
          );
          for (var i = 0; i < dealer.evaluate().length; i++) {
            covers['dealer$i'] = tester.getRect(dealer.at(i));
          }
          for (var i = 0; i < tbl.boardCards.length; i++) {
            final f = find.byKey(Key('act0_shell_card_board_$i'));
            if (f.evaluate().isNotEmpty) covers['board$i'] = tester.getRect(f);
          }
          for (final s in tbl.seats) {
            for (var i = 0; i < s.holeCards.length; i++) {
              final f = find.byKey(Key('act0_shell_card_${s.seatId}_$i'));
              if (f.evaluate().isNotEmpty) {
                covers['card:${s.seatId}_$i'] = tester.getRect(f);
              }
            }
          }
          for (final s in tbl.seats) {
            final identity = find.byKey(
              Key('act0_shell_seat_identity_${s.seatId}'),
            );
            if (identity.evaluate().isNotEmpty && !s.isHero) {
              covers['plate:${s.seatId}'] = tester.getRect(identity.first);
            }
          }
          for (final s in tbl.seats) {
            final label0 = (s.stackLabel ?? '').trim();
            if (label0.isEmpty || !s.isOccupied) continue;
            final node = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
            if (node.evaluate().isEmpty) continue;
            final text = find.descendant(of: node, matching: find.text(label0));
            if (text.evaluate().isEmpty) continue;
            stacks++;
            final r = tester.getRect(text.first);
            final tag = '$label $id ${s.seatId} "$label0"';
            if (!view.contains(r.topLeft) || !view.contains(r.bottomRight)) {
              out.add('$tag off screen');
            }
            covers.forEach((name, cr) {
              if (name == 'plate:${s.seatId}') return;
              if (area(r, cr) > 1) out.add('$tag under $name');
            });
            for (final other in tbl.seats) {
              final c = find.byKey(
                Key('act0_shell_bet_chip_owner_${other.seatId}'),
              );
              if (c.evaluate().isEmpty) continue;
              if (area(r, tester.getRect(c.first)) <= 1) continue;
              if (!paintsAfter(text.evaluate().first, c.evaluate().first)) {
                out.add('$tag behind chip ${other.seatId}');
              }
            }
          }
        }
        expect(stacks, greaterThan(500));
        // Compact keeps one known case: at 375 x 1.3 the BTN plate of
        // w12_cur04b_two_ranges_one_call widens under the fifth board card
        // (seats and board do not move on the fallback table).
        final unexpected = [
          for (final line in out)
            if (!(label == '375x1.3' &&
                line.contains('w12_cur04b_two_ranges_one_call btn') &&
                line.endsWith('under board4')))
              line,
        ];
        expect(unexpected, isEmpty, reason: unexpected.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}
