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

/// Emergency table, theory step 0, 375 x 1.3: the one authored mode where the
/// repair callout is visible. Each scene that is in that mode (callout shown,
/// academyFallback + integratedPerspectivePrototype, at least one bet chip)
/// is checked in the same frame: the amount text of every bet, the pot label
/// and the rank/suit corner of every card are not covered by anything painted
/// later. The test fails if the mode is not reached by enough scenes.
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

  double area(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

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

  testWidgets(
    'callout + emergency table + bet: amount text, pot and card corners clean',
    (tester) async {
      final out = <String>[];
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      await tester.runAsync(() async {
        await Act0F7SceneGateV1.masterTableStore.warmUp();
        await Act0F7SceneGateV1.premiumStore.warmUp();
      });
      var inMode = 0;
      final modeIds = <String>[];
      var amountsChecked = 0;
      var potsChecked = 0;
      var cornersChecked = 0;
      for (final wd in Act0ShellStateV1.authoredCatalog.worlds) {
        for (final l in wd.lessons) {
          for (final task in l.taskList) {
            final source = task.runner;
            if (source.table.seats.length < 2 || source.hideTable) continue;
            final id = task.taskId;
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
                        phase: Act0LessonPhaseV1.theory,
                        teachingStepIndex: 0,
                      ),
                      worldNumber: wd.worldNumber,
                      selectedWorldId: wd.worldId,
                      selectedLessonId: l.lessonId,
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
            if (thrown != null) out.add('$id threw $thrown');

            // Mode: the table widget itself says emergency; callout is shown.
            final tableEls = find
                .byWidgetPredicate(
                  (w) => w.runtimeType.toString() == '_Act0TableV1',
                )
                .evaluate();
            if (tableEls.isEmpty) continue;
            final tw = tableEls.first.widget as dynamic;
            final emergency =
                tw.academyFallback == true &&
                tw.integratedPerspectivePrototype == true;
            final callout = find.byKey(
              const Key('act0_shell_table_repair_callout'),
            );
            final chips = <String, Finder>{};
            for (final s in tbl.seats) {
              final c = find.byKey(
                Key('act0_shell_bet_chip_owner_${s.seatId}'),
              );
              if (c.evaluate().isNotEmpty) chips[s.seatId] = c;
            }
            if (!emergency || callout.evaluate().isEmpty || chips.isEmpty) {
              continue;
            }
            inMode++;
            modeIds.add(id);

            final later = <String, (Rect, Element)>{};
            void add(String k, Finder f) {
              final e = f.evaluate();
              if (e.isEmpty) return;
              later[k] = (tester.getRect(f.first), e.first);
            }

            add('callout', callout);
            add(
              'dealer',
              find.byKey(const Key('act0_shell_wave1_dealer_marker')),
            );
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
              if (chips.containsKey(s.seatId)) {
                add('chip:${s.seatId}', chips[s.seatId]!);
              }
            }

            // 1. Amount text of every bet (the text inside the chip).
            for (final s in tbl.seats) {
              final c = chips[s.seatId];
              if (c == null) continue;
              final label = s.bet?.amountLabel ?? '';
              final text = find.descendant(of: c, matching: find.text(label));
              if (label.isEmpty || text.evaluate().isEmpty) {
                out.add('$id chip:${s.seatId} amount text "$label" not found');
                continue;
              }
              amountsChecked++;
              final tr = tester.getRect(text.first);
              final te = text.evaluate().first;
              later.forEach((on, v) {
                if (on == 'chip:${s.seatId}') return;
                if (!paintsAfter(v.$2, te)) return;
                if (area(tr, v.$1) > 1) {
                  out.add('$id amount "$label" of ${s.seatId} covered by $on');
                }
              });
            }

            // 2. Pot label: not covered by cards, plates, tags, dealer, chips.
            final pot = find.byKey(
              const Key('act0_shell_wave1_pot_priority_stat'),
            );
            if (pot.evaluate().isNotEmpty) {
              potsChecked++;
              final pr = tester.getRect(pot.first);
              final pe = pot.evaluate().first;
              later.forEach((on, v) {
                if (on == 'callout' || !paintsAfter(v.$2, pe)) return;
                final share = area(pr, v.$1) / (pr.width * pr.height);
                if (share > 0.03) {
                  out.add('$id pot ${(share * 100).round()}% covered by $on');
                }
              });
              // The callout owns its own lane: it must not sit on the pot.
              final cr = tester.getRect(callout.first);
              if (area(pr, cr) > 1) out.add('$id callout overlaps the pot');
            }

            // 3. Rank/suit corner of each card (top-left 55% x 50%).
            later.forEach((cn, v) {
              if (!(cn.startsWith('card:') || cn.startsWith('board'))) return;
              cornersChecked++;
              final r0 = v.$1;
              final sym = Rect.fromLTWH(
                r0.left,
                r0.top,
                r0.width * 0.55,
                r0.height * 0.5,
              );
              later.forEach((on, o) {
                if (on == cn ||
                    on.startsWith('card:') ||
                    on.startsWith('board')) {
                  return;
                }
                if (on.startsWith('plate:') &&
                    cn.startsWith('card:${on.substring(6)}_')) {
                  return;
                }
                if (!paintsAfter(o.$2, v.$2)) return;
                if (area(sym, o.$1) / (sym.width * sym.height) > 0.03) {
                  out.add('$id $on over symbol of $cn');
                }
              });
            });
          }
        }
      }
      // Print the mode count so the run shows it was really reached.
      // ignore: avoid_print
      print(
        'MODE scenes=$inMode amounts=$amountsChecked pots=$potsChecked corners=$cornersChecked ${modeIds.join(',')}',
      );
      expect(inMode, greaterThan(0), reason: 'mode not reached');
      expect(amountsChecked, greaterThan(0));
      expect(potsChecked, greaterThan(0));
      expect(cornersChecked, greaterThan(0));
      expect(out, isEmpty, reason: out.join('\n'));
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
