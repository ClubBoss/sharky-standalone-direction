import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';

void main() {
  test(
    'R58 artwork and source-owned fact positions share one registration',
    () {
      const profile = act0R58MasterTableProfileV1;
      expect(profile.isValid, isTrue);
      expect(profile.supportsEmptySeats, isFalse);
      expect(profile.supportsFoldedSeatedPlayers, isTrue);

      for (final safeSize in [const Size(393, 759), const Size(375, 635)]) {
        final registration = profile.register(safeSize);
        final hero = registration.map(profile.seatAnchorsFromHero.first);
        expect(hero.dx, closeTo(safeSize.width / 2, .001));
        expect(hero.dy, closeTo(safeSize.height * .59, .001));
        final bounds = (Offset.zero & safeSize).deflate(12);
        for (final point in [
          ...profile.seatAnchorsFromHero,
          ...profile.holeCardAnchorsFromHero,
          ...profile.betAnchorsFromHero,
          ...profile.dealerAnchorsFromHero,
          profile.boardAnchor,
          profile.potAnchor,
        ]) {
          final position = registration.map(point);
          expect(bounds.contains(position), isTrue);
          expect(
            (registration.unmap(position) - point).distance,
            lessThan(1e-9),
          );
        }
        final far = registration.map(profile.seatAnchorsFromHero[3]);
        expect(far.dy, lessThan(registration.map(profile.potAnchor).dy));
        expect(registration.map(profile.boardAnchor).dy, lessThan(hero.dy));
        expect(
          registration.destinationRect.width /
              registration.destinationRect.height,
          closeTo(965 / 1630, .001),
        );
      }
    },
  );

  test('R58 upper blinds clear the lower players’ portraits', () {
    const profile = act0R58MasterTableProfileV1;
    const post = Act0SeatBetStateV1(
      kind: Act0SeatBetKindV1.post,
      label: 'SB',
      amountLabel: '0.5 BB',
    );
    const bet = Act0SeatBetStateV1(
      kind: Act0SeatBetKindV1.bet,
      label: 'Bet',
      amountLabel: '3 BB',
    );
    for (final view in [const Size(393, 759), const Size(375, 635)]) {
      final registration = profile.register(view);
      final geometry = TableGeometryV1.registered(registration);
      for (final (owner, neighbor) in [(2, 1), (4, 5)]) {
        final ownerCards = registration.map(
          profile.holeCardAnchorsFromHero[owner],
        );
        final blind = geometry.commitmentPoint(
          owner,
          farRevealedHeadsUp: false,
          bet: post,
        );
        final commitment = Offset(
          blind.dx * view.width,
          blind.dy * view.height,
        );
        final portrait = act0R58PortraitRegionsV1[neighbor];
        Offset mapPixels(Offset point) => registration.map(
          Offset(
            point.dx / profile.sourceSize.width,
            point.dy / profile.sourceSize.height,
          ),
        );
        final portraitBounds = Rect.fromPoints(
          mapPixels(portrait.topLeft),
          mapPixels(portrait.bottomRight),
        );
        // Reserve the compact blind marker at 1.3×.
        final marker = Rect.fromCenter(
          center: commitment,
          width: 40,
          height: 28,
        );

        final cardWidth =
            registration.destinationRect.width * profile.opponentCardWidth;
        final cardBacks = Rect.fromCenter(
          center: ownerCards,
          width: cardWidth * (2 + 4 / 22),
          height: cardWidth * 1.16,
        );
        expect(commitment.dy, lessThan(ownerCards.dy));
        expect(marker.overlaps(portraitBounds), isFalse);
        expect(marker.overlaps(cardBacks), isFalse);
        expect(
          geometry.commitmentPoint(owner, farRevealedHeadsUp: false, bet: bet),
          geometry.normalizedViewportPoint(profile.betAnchorsFromHero[owner]),
        );
      }
    }
  });
}
