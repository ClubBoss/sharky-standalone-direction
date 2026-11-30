import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_f7_scene_source_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_lesson_runner_shell_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_shell_state_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_profile_v1.dart';
import 'package:poker_analyzer/ui_v2/act0_shell/act0_w1_rules_check_v1.dart';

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

  test(
    'R58 far-center posted SB/BB flank left/right and clear slot-3 cards',
    () {
      const profile = act0R58MasterTableProfileV1;
      const sbPost = Act0SeatBetStateV1(
        kind: Act0SeatBetKindV1.post,
        label: 'SB',
        amountLabel: '0.5 BB',
      );
      const bbPost = Act0SeatBetStateV1(
        kind: Act0SeatBetKindV1.post,
        label: 'BB',
        amountLabel: '1 BB',
      );
      for (final view in [const Size(393, 759), const Size(375, 635)]) {
        final registration = profile.register(view);
        final geometry = TableGeometryV1.registered(registration);
        final sbPoint = geometry.commitmentPoint(
          3,
          farRevealedHeadsUp: false,
          bet: sbPost,
          isSmallBlindSeat: true,
        );
        final bbPoint = geometry.commitmentPoint(
          3,
          farRevealedHeadsUp: false,
          bet: bbPost,
          isSmallBlindSeat: false,
        );
        final centerCards = registration.map(
          profile.holeCardAnchorsFromHero[3],
        );
        expect(sbPoint.dx * view.width, lessThan(centerCards.dx));
        expect(bbPoint.dx * view.width, greaterThan(centerCards.dx));
      }
    },
  );

  testWidgets('R58 six-max admission regression floor across W1–W12 and J1', (
    tester,
  ) async {
    final sixMaxTables = <Act0TableStateV1>[];
    for (final world in Act0ShellStateV1.sample.worlds) {
      for (final lesson in world.lessons) {
        for (final task in lesson.taskList) {
          final table = task.runner.table;
          if (!task.runner.hideTable &&
              table.seats.length == 6 &&
              table.seats.every((s) => s.isOccupied)) {
            sixMaxTables.add(table);
          }
        }
      }
    }
    expect(sixMaxTables.length, greaterThanOrEqualTo(470));

    late BuildContext refContext;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(393, 759),
            textScaler: TextScaler.linear(1.0),
          ),
          child: Builder(
            builder: (c) {
              refContext = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    int admittedRef = 0;
    for (final table in sixMaxTables) {
      final reason = act0MasterTableRejectionReasonV1(
        refContext,
        const Size(393, 759),
        Act0F7SceneSourceV1(scenarioKey: 'test', tables: {'decision': table}),
      );
      if (reason == null) admittedRef++;
    }
    expect(admittedRef, greaterThanOrEqualTo(415));

    // J1 six-max question admits on R58; empty-seat J1 question cleanly falls back.
    final j1Postflop = act0W1RulesQuestionsV1.firstWhere(
      (q) => q.id == 'postflop_two_left',
    );
    final j1EmptySeat = act0W1RulesQuestionsV1.firstWhere(
      (q) => q.id == 'check_behind',
    );
    expect(
      act0MasterTableRejectionReasonV1(
        refContext,
        const Size(393, 759),
        Act0F7SceneSourceV1(
          scenarioKey: 'j1_postflop',
          tables: {'decision': j1Postflop.runner(0).table},
        ),
      ),
      isNull,
    );
    expect(
      act0MasterTableRejectionReasonV1(
        refContext,
        const Size(393, 759),
        Act0F7SceneSourceV1(
          scenarioKey: 'j1_empty',
          tables: {'decision': j1EmptySeat.runner(0).table},
        ),
      ),
      contains('empty_seat'),
    );

    late BuildContext compactContext;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(375, 635),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Builder(
            builder: (c) {
              compactContext = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    int admittedCompact = 0;
    for (final table in sixMaxTables) {
      final reason = act0MasterTableRejectionReasonV1(
        compactContext,
        const Size(375, 635),
        Act0F7SceneSourceV1(scenarioKey: 'test', tables: {'decision': table}),
      );
      if (reason == null) admittedCompact++;
    }
    expect(admittedCompact, greaterThanOrEqualTo(340));
  });
}
