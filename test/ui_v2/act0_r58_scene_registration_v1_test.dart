import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
