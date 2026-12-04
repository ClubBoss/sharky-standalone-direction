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

/// C/V7 TABLE-01.STACKS (bets, not edge touches): across the whole catalog,
/// question and explanation, the amount of a bet chip (its lower 45 %) is not
/// hidden by anything painted after it: board cards, seat plates, tags, the
/// dealer button or another chip. Placement must use the board and centre
/// column where they really are, including the emergency-table shift.
/// Theory frames at step 0 are where the emergency table shows the repair
/// callout (19 catalog scenes reach it at 375 x 1.3; none at 393). The board
/// and pot are drawn with the callout lane offset, and the clearance of plates
/// and bets now starts from that same position. This guards bet amounts and board there.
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
  final sizes = [('375x1.3', const Size(375, 812), 1.3)];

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
      'bet amounts stay readable $label',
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
          for (final phase in [Act0LessonPhaseV1.theory]) {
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
                        phase: phase,
                        teachingStepIndex: 0,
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
            if (thrown != null) out.add('$label $id threw $thrown');
            final amountsOf = <String, Rect>{};
            final chipEls = <String, Element>{};
            for (final s in tbl.seats) {
              final c = find.byKey(
                Key('act0_shell_bet_chip_owner_${s.seatId}'),
              );
              if (c.evaluate().isEmpty) continue;
              final r = tester.getRect(c.first);
              amountsOf[s.seatId] = Rect.fromLTRB(
                r.left,
                r.top + r.height * 0.55,
                r.right,
                r.bottom,
              );
              chipEls[s.seatId] = c.evaluate().first;
            }
            final over = <String, (Rect, Element)>{};
            void add(String k, Finder f) {
              final e = f.evaluate();
              if (e.isEmpty) return;
              over[k] = (tester.getRect(f.first), e.first);
            }

            for (var i = 0; i < tbl.boardCards.length; i++) {
              add('board$i', find.byKey(Key('act0_shell_card_board_$i')));
            }
            for (final s in tbl.seats) {
              add(
                'plate:${s.seatId}',
                find.byKey(Key('act0_shell_seat_identity_${s.seatId}')),
              );
              add(
                'tags:${s.seatId}',
                find.byKey(Key('act0_shell_marker_cluster_${s.seatId}')),
              );
              for (var i = 0; i < s.holeCards.length; i++) {
                add(
                  'card:${s.seatId}_$i',
                  find.byKey(Key('act0_shell_card_${s.seatId}_$i')),
                );
              }
              if (amountsOf.containsKey(s.seatId)) {
                add(
                  'chip:${s.seatId}',
                  find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}')),
                );
              }
            }
            add(
              'dealer',
              find.byKey(const Key('act0_shell_wave1_dealer_marker')),
            );
            for (final s in tbl.seats) {
              final c = find.byKey(
                Key('act0_shell_bet_chip_owner_${s.seatId}'),
              );
              if (c.evaluate().isEmpty) continue;
              final body = tester.getRect(c.first);
              for (var i = 0; i < tbl.boardCards.length; i++) {
                final f = find.byKey(Key('act0_shell_card_board_$i'));
                if (f.evaluate().isEmpty) continue;
                final share =
                    area(body, tester.getRect(f)) / (body.width * body.height);
                if (share > 0.05) {
                  out.add(
                    '$label $id $phase chip:${s.seatId} ${(share * 100).round()}% on board$i',
                  );
                }
              }
            }
            amountsOf.forEach((seatId, amount) {
              checkedCards++;
              var hidden = 0.0;
              final by = <String>[];
              over.forEach((on, v) {
                if (on == 'chip:$seatId') return;
                if (!paintsAfter(v.$2, chipEls[seatId]!)) return;
                final share =
                    area(amount, v.$1) / (amount.width * amount.height);
                if (share > 0) by.add(on);
                hidden += share;
              });
              if (hidden > 0.3) {
                out.add(
                  '$label $id $phase chip:$seatId amount ${(hidden * 100).round()}% hidden by ${by.join(',')}',
                );
              }
            });
          }
        }
        expect(checkedCards, greaterThan(40));
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}
