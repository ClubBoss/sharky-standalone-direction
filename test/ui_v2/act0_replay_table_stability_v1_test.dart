import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_attempt_replay_screen_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_imported_hand_v1.dart';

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
  for (final (size, scale) in [
    (const Size(393, 852), 1.0),
    (const Size(430, 932), 1.0),
    (const Size(375, 667), 1.3),
  ]) {
    testWidgets(
      'street summary growth does not move the replay table at ${size.width} / $scale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Act0AttemptReplayScreenV1.ownHand(
                hand: Act0ImportedHandV1.parsePokerStars(_hand),
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final table = find.byKey(const Key('act0_attempt_replay_table'));
        final scrollable = find
            .descendant(
              of: find.byKey(const Key('act0_attempt_replay_screen')),
              matching: find.byType(Scrollable),
            )
            .first;
        Offset? initial;
        for (final (street, count) in [
          ('Flop', 3),
          ('Turn', 4),
          ('River', 5),
        ]) {
          final jump = find.text(street).first;
          await tester.ensureVisible(jump);
          await tester.tap(jump);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(Key('act0_shell_card_board_${count - 1}')),
            findsOneWidget,
          );
          expect(find.byKey(Key('act0_shell_card_board_$count')), findsNothing);
          final offset =
              tester.getTopLeft(table) +
              Offset(
                0,
                tester.state<ScrollableState>(scrollable).position.pixels,
              );
          initial ??= offset;
          expect(
            offset.dx,
            closeTo(initial.dx, 0.01),
            reason: '$street horizontal drift',
          );
          expect(
            offset.dy,
            closeTo(initial.dy, 0.01),
            reason: '$street vertical drift',
          );
        }
        expect(find.textContaining('Ad 7c 2s Kh 9d'), findsWidgets);
      },
    );
  }
}
