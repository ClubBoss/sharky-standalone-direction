import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_replay_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_gate_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_imported_hand_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';

/// TABLE-02.BOARD / REVEAL on the real Replay screen: one dense six-handed deal
/// with a bet on every street, stepped Flop -> Turn -> River at 393 and 430
/// (and 375 x 1.3). The board shows exactly the dealt cards in the source order
/// and rank/suit, no later card is drawn early, nothing painted later covers a
/// card's rank/suit corner or a stack amount, and the pot pill stays off the
/// board. Not asserted here (reported in the PR): the table's own position in
/// the scrolling Replay column moves down 40 px per street because the street
/// summary above it gains lines.
const _hand = '''
PokerStars Hand #900000000777:  Hold'em No Limit (\$0.05/\$0.10 USD) - 2026/11/23 02:13:00 ET
Table 'Synthetic Shore' 6-max Seat #6 is the button
Seat 1: AaExample (\$10 in chips)
Seat 2: BbExample (\$10 in chips)
Seat 3: CcExample (\$10 in chips)
Seat 4: DdExample (\$10 in chips)
Seat 5: HeroExample (\$10 in chips)
Seat 6: FfExample (\$10 in chips)
AaExample: posts small blind \$0.05
BbExample: posts big blind \$0.10
*** HOLE CARDS ***
Dealt to HeroExample [Ac Kc]
CcExample: raises \$0.20 to \$0.30
DdExample: folds
HeroExample: calls \$0.30
FfExample: calls \$0.30
AaExample: folds
BbExample: calls \$0.20
*** FLOP *** [Ad 7c 2s]
BbExample: checks
CcExample: bets \$0.60
HeroExample: calls \$0.60
FfExample: folds
BbExample: folds
*** TURN *** [Ad 7c 2s] [Kh]
CcExample: bets \$1.00
HeroExample: calls \$1.00
*** RIVER *** [Ad 7c 2s Kh] [9d]
CcExample: checks
HeroExample: bets \$2.00
CcExample: calls \$2.00
*** SHOW DOWN ***
HeroExample: shows [Ac Kc] (two pair, Aces and Kings)
CcExample: shows [Ah Th] (a pair of Aces)
HeroExample collected \$8.05 from pot
*** SUMMARY ***
Total pot \$8.45 | Rake \$0.40
Board [Ad 7c 2s Kh 9d]
Seat 1: AaExample (small blind) folded before Flop
Seat 2: BbExample (big blind) folded on the Flop
Seat 3: CcExample showed [Ah Th] and lost with a pair of Aces
Seat 4: DdExample folded before Flop (didn't bet)
Seat 5: HeroExample showed [Ac Kc] and won (\$8.05) with two pair, Aces and Kings
Seat 6: FfExample (button) folded on the Flop
''';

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

  final sizes = [
    ('393', const Size(393, 852), 1.0),
    ('430', const Size(430, 932), 1.0),
    ('375x1.3', const Size(375, 812), 1.3),
  ];
  double area(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  for (final (label, size, scale) in sizes) {
    testWidgets(
      'dense hand Replay Flop -> Turn -> River $label',
      (tester) async {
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
        final hand = Act0ImportedHandV1.parsePokerStars(_hand);
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            theme: ThemeData(fontFamily: 'Act0VisualSweep'),
            home: Scaffold(
              body: SafeArea(
                child: Act0AttemptReplayScreenV1.ownHand(
                  hand: hand,
                  onClose: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        final out = <String>[];
        List<Rect>? prev;
        var maxJump = 0.0;
        var checkedStreets = 0;
        for (final (street, count) in [
          ('Flop', 3),
          ('Turn', 4),
          ('River', 5),
        ]) {
          final button = find.text(street);
          expect(button, findsWidgets, reason: '$label no $street control');
          await tester.ensureVisible(button.first);
          await tester.tap(button.first);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 2500));
          final thrown = tester.takeException();
          if (thrown != null) out.add('$label $street threw $thrown');
          final scene = tester.widget<Act0TableSceneV1>(
            find.byType(Act0TableSceneV1),
          );
          final tbl = scene.table;
          final tag = '$label $street';
          if (tbl.boardCards.length != count) {
            out.add('$tag board has ${tbl.boardCards.length}, want $count');
          }
          for (var i = 0; i < count; i++) {
            if (i < tbl.boardCards.length &&
                tbl.boardCards[i].label != hand.board[i]) {
              out.add(
                '$tag board$i ${tbl.boardCards[i].label} != ${hand.board[i]}',
              );
            }
          }
          final board = <Rect>[];
          for (var i = 0; i < tbl.boardCards.length; i++) {
            final f = find.byKey(Key('act0_shell_card_board_$i'));
            if (f.evaluate().isEmpty) {
              out.add('$tag board$i not drawn');
              continue;
            }
            board.add(tester.getRect(f));
          }
          if (find
              .byKey(Key('act0_shell_card_board_${tbl.boardCards.length}'))
              .evaluate()
              .isNotEmpty) {
            out.add('$tag a later board card is drawn early');
          }
          final plates = <String, Rect>{};
          for (final s in tbl.seats) {
            final f = find.byKey(Key('act0_shell_seat_identity_${s.seatId}'));
            if (f.evaluate().isNotEmpty && !s.isHero) {
              plates[s.seatId] = tester.getRect(f.first);
            }
          }
          for (var i = 0; i < board.length; i++) {
            final sym = Rect.fromLTWH(
              board[i].left,
              board[i].top,
              board[i].width * 0.55,
              board[i].height * 0.5,
            );
            plates.forEach((sid, p) {
              if (area(sym, p) / (sym.width * sym.height) > 0.03) {
                out.add('$tag plate:$sid over symbol of board$i');
              }
            });
          }
          final pot = find.byKey(
            const Key('act0_shell_wave1_pot_priority_stat'),
          );
          if (pot.evaluate().isNotEmpty) {
            final pr = tester.getRect(pot.first);
            for (var i = 0; i < board.length; i++) {
              if (area(pr, board[i]) > 2) out.add('$tag pot over board$i');
            }
          }
          for (final s in tbl.seats) {
            final label0 = (s.stackLabel ?? '').trim();
            if (label0.isEmpty || !s.isOccupied) continue;
            final node = find.byKey(Key('act0_shell_seat_node_${s.seatId}'));
            if (node.evaluate().isEmpty) continue;
            final text = find.descendant(of: node, matching: find.text(label0));
            if (text.evaluate().isEmpty) continue;
            final r = tester.getRect(text.first);
            for (var i = 0; i < board.length; i++) {
              if (area(r, board[i]) > 1) {
                out.add('$tag ${s.seatId} stack under board$i');
              }
            }
            plates.forEach((sid, p) {
              if (sid != s.seatId && area(r, p) > 1) {
                out.add('$tag ${s.seatId} stack under plate:$sid');
              }
            });
          }
          checkedStreets++;
        }
        expect(checkedStreets, 3);
        expect(out, isEmpty, reason: out.join('\n'));
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
