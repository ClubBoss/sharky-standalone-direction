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

/// 320 is a safety check, not a promise. These scenes stay geometry-bound there:
/// two causes, found by measuring (see PR #1018): side plates leave the board
/// less room than its width, and a top-seat chip sits 1-3 px into the board's
/// first row. The set may shrink but must not grow; an exception always fails.
///
/// C/V7 TABLE-01.CARDS (readability, not edge touches): across the whole
/// catalog, question and explanation, nothing painted later (plate, tag,
/// dealer button) covers more than 3 % of a card's rank/suit corner (its
/// top-left 55 % x 50 %), and a bet chip that reaches that corner is painted
/// before the card, so the card stays on top. No exceptions at 393, 430, 375 x 1.3 and 350.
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
  final sizes = [('320', const Size(320, 640), 1.0)];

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
    testWidgets('320 residual does not grow', (tester) async {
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
        for (final phase in [
          Act0LessonPhaseV1.drill,
          Act0LessonPhaseV1.review,
        ]) {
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
          if (thrown != null) out.add('$label $id threw $thrown');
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
          final chips = <String, Rect>{};
          for (final s in tbl.seats) {
            final c = find.byKey(Key('act0_shell_bet_chip_owner_${s.seatId}'));
            if (c.evaluate().isNotEmpty)
              chips['chip:${s.seatId}'] = tester.getRect(c.first);
          }
          covers.forEach((cn, r0) {
            checkedCards++;
            if (!(cn.startsWith('card:') || cn.startsWith('board'))) return;
            if (cn.startsWith('board') && !cn.startsWith('board')) return;
            final sym = Rect.fromLTWH(
              r0.left,
              r0.top,
              r0.width * 0.55,
              r0.height * 0.5,
            );
            covers.forEach((on, o) {
              if (on == cn || on.startsWith('card:') || on.startsWith('board'))
                return;
              if (on.startsWith('plate:') &&
                  cn.startsWith('card:${on.substring(6)}_'))
                return;
              if (area(sym, o) / (sym.width * sym.height) > 0.03)
                out.add('$label $id $phase $on over symbol of $cn');
            });
            chips.forEach((on, o) {
              if (area(sym, o) > 2) {
                final seatId = on.substring(5);
                final cf = find.byKey(
                  Key(
                    cn.startsWith('board')
                        ? 'act0_shell_card_board_${cn.substring(5)}'
                        : 'act0_shell_card_${cn.substring(5)}',
                  ),
                );
                final chf = find.byKey(
                  Key('act0_shell_bet_chip_owner_$seatId'),
                );
                if (cf.evaluate().isEmpty || chf.evaluate().isEmpty) {
                  out.add('$label $id $phase $on over $cn: element missing');
                } else if (paintsAfter(
                  chf.evaluate().first,
                  cf.evaluate().first,
                ))
                  out.add('$label $id $phase $on drawn over symbol of $cn');
              }
            });
          });
        }
      }
      expect(checkedCards, greaterThan(100));
      // An exception fails the test even in a known scene.
      final threw = out.where((l) => l.contains(' threw ')).toList();
      expect(threw, isEmpty, reason: threw.join('\n'));
      // Each finding is pinned by scene, phase, what covers and which card.
      final found = {
        for (final l in out)
          if (!l.contains(' threw ')) l.substring(l.indexOf(' ') + 1),
      };
      File(
        '/tmp/res320.txt',
      ).writeAsStringSync((found.toList()..sort()).join('\n'));
      final fresh = found.difference(_residual320);
      expect(fresh, isEmpty, reason: 'new 320 overlaps:\n${fresh.join('\n')}');
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}

/// scene, phase, what covers, which card. Findings may disappear, not appear.
const _residual320 = <String>{
  'button_advantage_button_last Act0LessonPhaseV1.drill plate:bb over symbol of board0',
  'button_advantage_button_last Act0LessonPhaseV1.review plate:bb over symbol of board0',
  'button_advantage_button_recap Act0LessonPhaseV1.drill plate:sb over symbol of board0',
  'button_advantage_button_recap Act0LessonPhaseV1.review plate:sb over symbol of board0',
  'button_advantage_position_repair_btn_last_postflop Act0LessonPhaseV1.drill plate:bb over symbol of board0',
  'button_advantage_position_repair_btn_last_postflop Act0LessonPhaseV1.review plate:bb over symbol of board0',
  'connected_boards_w5_connected_read_bet Act0LessonPhaseV1.drill chip:bb drawn over symbol of board1',
  'connected_boards_w5_connected_read_bet Act0LessonPhaseV1.review chip:bb drawn over symbol of board1',
  'connected_boards_w5_raise_read_guided Act0LessonPhaseV1.drill chip:bb drawn over symbol of board1',
  'connected_boards_w5_raise_read_guided Act0LessonPhaseV1.review chip:bb drawn over symbol of board1',
  'first_table_guide_shared_cards_repair Act0LessonPhaseV1.drill plate:sb over symbol of board0',
  'first_table_guide_shared_cards_repair Act0LessonPhaseV1.review plate:sb over symbol of board0',
  'hand_rankings_quads_drill Act0LessonPhaseV1.drill plate:bb over symbol of board1',
  'hand_rankings_quads_drill Act0LessonPhaseV1.drill plate:bb over symbol of board2',
  'showdown_foldout_drill Act0LessonPhaseV1.drill plate:sb over symbol of board0',
  'showdown_foldout_drill Act0LessonPhaseV1.review plate:sb over symbol of board0',
  'showdown_theory Act0LessonPhaseV1.drill plate:sb over symbol of board0',
  'showdown_theory Act0LessonPhaseV1.review plate:sb over symbol of board0',
  'w10_checkpoint_guardrail_line Act0LessonPhaseV1.drill plate:hj over symbol of board0',
  'w10_checkpoint_guardrail_line Act0LessonPhaseV1.review plate:hj over symbol of board0',
  'w10_vs_caller_value_heavier Act0LessonPhaseV1.drill dealer0 over symbol of board0',
  'w10_vs_caller_value_heavier Act0LessonPhaseV1.drill tags:btn over symbol of board0',
  'w10_vs_caller_value_heavier Act0LessonPhaseV1.review dealer0 over symbol of board0',
  'w10_vs_caller_value_heavier Act0LessonPhaseV1.review tags:btn over symbol of board0',
  'w11_y5d_two_pot_call Act0LessonPhaseV1.drill plate:bb over symbol of board1',
  'w11_y5d_two_pot_call Act0LessonPhaseV1.review plate:bb over symbol of board1',
  'w4_price_find_bettor Act0LessonPhaseV1.drill chip:co drawn over symbol of board1',
  'w4_price_find_bettor Act0LessonPhaseV1.review chip:co drawn over symbol of board1',
  'w4_protection_guided_raise_read Act0LessonPhaseV1.drill chip:bb drawn over symbol of board1',
  'w4_protection_guided_raise_read Act0LessonPhaseV1.review chip:bb drawn over symbol of board1',
  'w4_value_worse_call_seat Act0LessonPhaseV1.drill plate:bb over symbol of board0',
  'w4_value_worse_call_seat Act0LessonPhaseV1.review plate:bb over symbol of board0',
  'w6_check_line_call Act0LessonPhaseV1.drill plate:hj over symbol of board0',
  'w6_check_line_call Act0LessonPhaseV1.review plate:hj over symbol of board0',
  'w6_check_line_fold Act0LessonPhaseV1.drill plate:hj over symbol of board0',
  'w6_check_line_fold Act0LessonPhaseV1.review plate:hj over symbol of board0',
  'w6_check_raise_read Act0LessonPhaseV1.drill chip:bb drawn over symbol of board1',
  'w6_check_raise_read Act0LessonPhaseV1.review chip:bb drawn over symbol of board1',
  'what_poker_is_side_pot_eligibility Act0LessonPhaseV1.drill chip:bb drawn over symbol of board1',
  'what_poker_is_side_pot_eligibility Act0LessonPhaseV1.review chip:bb drawn over symbol of board1',
};
