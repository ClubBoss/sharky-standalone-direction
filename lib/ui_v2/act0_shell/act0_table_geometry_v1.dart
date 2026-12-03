part of 'act0_lesson_runner_shell_v1.dart';

/// Table positions in the provider's normalized coordinate space.
/// Registered art uses its source image space. Preview uses the viewport.
class TableGeometryV1 {
  TableGeometryV1.registered(Act0SceneRegistrationV1 registration)
    : this._(
        viewport: registration.viewport,
        referenceWidth: registration.destinationRect.width,
        map: registration.map,
        seatAnchors: registration.profile.seatAnchorsFromHero,
        betAnchors: registration.profile.betAnchorsFromHero,
        cardAnchors: registration.profile.holeCardAnchorsFromHero,
        dealerAnchors: registration.profile.dealerAnchorsFromHero,
        boardAnchor: registration.profile.boardAnchor,
        potAnchor: registration.profile.potAnchor,
        streetAnchor: registration.profile.streetAnchor,
        clueAnchor: registration.profile.clueAnchor,
        heroCardWidth: registration.profile.heroCardWidth,
        opponentCardWidth: registration.profile.opponentCardWidth,
        boardCardWidth: registration.profile.boardCardWidth,
        heroCardTilt: registration.profile.heroCardTilt,
        registeredCardClearance: true,
        masterTable:
            registration.profile.framing == Act0SceneFramingV1.masterTable,
      );

  /// Placeholder ring, starting at the hero and continuing in source order.
  factory TableGeometryV1.preview({
    required Size viewport,
    required int seatCount,
  }) {
    if (seatCount < 2 || seatCount > 9) {
      throw RangeError.range(seatCount, 2, 9, 'seatCount');
    }
    const center = Offset(.5, .5);
    final seats = List<Offset>.generate(seatCount, (index) {
      final angle = 2 * math.pi * index / seatCount;
      return Offset(.5 - .35 * math.sin(angle), .5 + .34 * math.cos(angle));
    }, growable: false);
    return TableGeometryV1._(
      viewport: viewport,
      referenceWidth: viewport.width,
      map: (point) =>
          Offset(point.dx * viewport.width, point.dy * viewport.height),
      seatAnchors: List.unmodifiable(seats),
      betAnchors: List.unmodifiable([
        for (final seat in seats) Offset.lerp(seat, center, .27)!,
      ]),
      cardAnchors: List.unmodifiable([
        for (final seat in seats) seat.translate(0, -.065),
      ]),
      dealerAnchors: List.unmodifiable([
        for (final seat in seats)
          seat.translate(seat.dx < .5 ? .105 : -.105, .025),
      ]),
      boardAnchor: const Offset(.5, .49),
      potAnchor: const Offset(.5, .58),
      streetAnchor: const Offset(.5, .41),
      clueAnchor: const Offset(.5, .35),
      heroCardWidth: .085,
      opponentCardWidth: .045,
      boardCardWidth: .066,
      heroCardTilt: .035,
    );
  }

  const TableGeometryV1._({
    required this.viewport,
    required this.referenceWidth,
    required this.map,
    required this.seatAnchors,
    required this.betAnchors,
    required this.cardAnchors,
    required this.dealerAnchors,
    required this.boardAnchor,
    required this.potAnchor,
    required this.streetAnchor,
    required this.clueAnchor,
    required this.heroCardWidth,
    required this.opponentCardWidth,
    required this.boardCardWidth,
    required this.heroCardTilt,
    this.registeredCardClearance = false,
    this.masterTable = false,
  });

  final Size viewport;
  final double referenceWidth;
  final Offset Function(Offset) map;
  final List<Offset> seatAnchors, betAnchors, cardAnchors, dealerAnchors;
  final Offset boardAnchor, potAnchor, streetAnchor, clueAnchor;
  final double heroCardWidth, opponentCardWidth, boardCardWidth, heroCardTilt;
  final bool registeredCardClearance;
  final bool masterTable;

  // The master plate gives both central values a fixed lane between the
  // upper-flank commitments. Narrower labels keep their natural width.
  double potLaneWidth(bool hasPrice) =>
      referenceWidth * (hasPrice ? (masterTable ? .46 : .60) : .23);

  Offset normalizedViewportPoint(Offset anchor) {
    final point = map(anchor);
    return Offset(point.dx / viewport.width, point.dy / viewport.height);
  }

  /// Keep the registered opponent nameplates clear of their own card backs.
  /// The upper flank plates move outward; the far plate moves upward. Cards,
  /// source image and commitment anchors stay unchanged. Apply the offsets
  /// by slot rather than visibility so a plate does not jump on fold/reveal.
  /// Offsets are logical pixels rather than a new art calibration.
  Offset seatIdentityPoint(int slot) {
    final point = map(seatAnchors[slot]);
    final clearance = registeredCardClearance && !masterTable
        ? switch (slot) {
            2 => const Offset(-15, 0),
            3 => const Offset(0, -7),
            4 => const Offset(15, 0),
            _ => Offset.zero,
          }
        : Offset.zero;
    final cleared = point + clearance;
    return Offset(cleared.dx / viewport.width, cleared.dy / viewport.height);
  }

  /// A revealed far opponent's two cards occupy the central space where
  /// that seat's commitment normally sits. In the heads-up registered
  /// layout the adjacent flank is empty of live cards/commitments, so place
  /// this carrier beside the owner's cards and above the central cue.
  /// Other seats, procedural layouts and concealed-card scenes keep their
  /// existing anchors.
  Offset commitmentPoint(
    int slot, {
    required bool farRevealedHeadsUp,
    Act0SeatBetStateV1? bet,
    bool isSmallBlindSeat = false,
  }) {
    final postedBlind = masterTable && _isPostedBlindV1(bet);
    final anchor = postedBlind
        ? (slot == 3
              ? (_isSmallBlindPostV1(bet!, isSmallBlindSeat: isSmallBlindSeat)
                    ? act0R58FarSmallBlindPostAnchorV1
                    : act0R58FarBigBlindPostAnchorV1)
              : act0R58UpperBlindPostAnchorsV1[slot])
        : (masterTable && slot == 3 && farRevealedHeadsUp
              ? act0R58FarRevealedBetAnchorV1
              : null);
    final point = map(anchor ?? betAnchors[slot]);
    final cleared =
        registeredCardClearance &&
            !masterTable &&
            slot == 3 &&
            farRevealedHeadsUp
        ? point + const Offset(40, -12)
        : point;
    return Offset(cleared.dx / viewport.width, cleared.dy / viewport.height);
  }

  /// Centre of the dealer puck of [slot], in viewport pixels.
  ///
  /// Off the master table this is the registered anchor. On the master table
  /// the puck keeps that anchor (hugging its owner's plate) unless it would
  /// sit on a place where some other thing can be drawn on this table:
  /// any seat's chip anchor of any kind, any seat's hole cards (face up or
  /// down), any other seat's plate. It then takes the first of the
  /// remaining spots beside its OWN plate, in a fixed order: the mirrored
  /// side of the plate, then above it, then below it, on the same side as
  /// the registered anchor. The spot depends only on the table geometry,
  /// never on the bets, cards or beat on screen, so the button stays where
  /// it is for the whole hand and through Replay. The one rule covers every
  /// seat; when no spot is free the registered anchor is kept and the
  /// layout guard (which measures the puck) sends the scene to the fallback.
  Offset dealerCenter(int slot) {
    final home = map(dealerAnchors[slot]);
    if (!masterTable) return home;
    Offset px(Offset n) =>
        Offset(n.dx * viewport.width, n.dy * viewport.height);
    final size = act0R58DealerSizeV1;
    final plates = [
      for (var j = 0; j < seatAnchors.length; j++)
        Rect.fromCenter(
          center: px(seatIdentityPoint(j)),
          width: act0R58PlateSizeV1.width,
          height: act0R58PlateSizeV1.height,
        ),
    ];
    final obstacles = <Rect>[
      for (var j = 0; j < plates.length; j++)
        if (j != slot) plates[j],
    ];
    Rect box(Offset center, Size s) =>
        Rect.fromCenter(center: center, width: s.width, height: s.height);
    final chipBox = act0R58DealerChipBoxV1;
    final blindBox = act0R58DealerBlindBoxV1;
    for (var j = 0; j < seatAnchors.length; j++) {
      obstacles.add(box(map(betAnchors[j]), chipBox));
      final upper = act0R58UpperBlindPostAnchorsV1[j];
      if (upper != null) obstacles.add(box(map(upper), blindBox));
      final cardWidth =
          referenceWidth * (j == 0 ? heroCardWidth : opponentCardWidth);
      for (final revealed in const [false, true]) {
        for (final price in const [false, true]) {
          if (j == 0 && (revealed || price)) continue;
          obstacles.add(
            box(
              map(
                holeCardsAnchor(j, revealedOpponent: revealed, hasPrice: price),
              ),
              Size(2 * cardWidth + 4, cardWidth * (revealed ? 1.45 : 1.16)),
            ),
          );
        }
      }
    }
    obstacles
      ..add(box(map(act0R58FarSmallBlindPostAnchorV1), blindBox))
      ..add(box(map(act0R58FarBigBlindPostAnchorV1), blindBox))
      ..add(box(map(act0R58FarRevealedBetAnchorV1), chipBox));

    final plate = plates[slot];
    final side = home.dx >= plate.center.dx ? 1.0 : -1.0;
    final reach = (home.dx - plate.center.dx).abs();
    final corner = plate.width / 2 - size.width / 2;
    final candidates = <Offset>[
      home,
      Offset(plate.center.dx - side * reach, home.dy),
      Offset(plate.center.dx + side * corner, plate.top - size.height / 2),
      Offset(plate.center.dx + side * corner, plate.bottom + size.height / 2),
    ];
    final usable = (Offset.zero & viewport).deflate(2);
    double gap(Rect a, Rect b) {
      final dx = math.max(0.0, math.max(a.left - b.right, b.left - a.right));
      final dy = math.max(0.0, math.max(a.top - b.bottom, b.top - a.bottom));
      return Offset(dx, dy).distance;
    }

    bool free(Offset c) {
      final d = box(c, size);
      if (!usable.contains(d.topLeft) || !usable.contains(d.bottomRight)) {
        return false;
      }
      if (obstacles.any(d.overlaps)) return false;
      final own = gap(d, plate);
      return plates.indexed.every((e) => e.$1 == slot || gap(d, e.$2) > own);
    }

    for (final c in candidates) {
      if (free(c)) return c;
    }
    return home;
  }

  Offset holeCardsAnchor(
    int slot, {
    required bool revealedOpponent,
    required bool hasPrice,
  }) {
    final anchor = cardAnchors[slot];
    if (!registeredCardClearance || !revealedOpponent) return anchor;
    if (masterTable) {
      return anchor +
          switch (slot) {
            1 => const Offset(.055, .028),
            2 => const Offset(.045, .028),
            3 => const Offset(0, .016),
            4 => const Offset(-.045, .028),
            5 => const Offset(-.055, .028),
            _ => Offset.zero,
          };
    }
    return anchor +
        switch (slot) {
          3 => const Offset(0, .028),
          5 when hasPrice => const Offset(.08, -.045),
          _ => Offset.zero,
        };
  }

  static Offset proceduralCenterOffset(double height, bool hasRepairCallout) =>
      Offset(0, hasRepairCallout ? height * .075 : 0);

  static List<Offset> proceduralSeatAnchors(
    Act0ShellTableVisualVariantV1 variant, {
    bool compactBottomDockClearance = false,
    bool useAnswerListPerimeterRing = false,
  }) {
    switch (variant) {
      case Act0ShellTableVisualVariantV1.classic:
        return _classicSeatAnchors;
      case Act0ShellTableVisualVariantV1.refinedDev2:
        if (compactBottomDockClearance) {
          final heroY = useAnswerListPerimeterRing ? 0.86 : 0.80;
          return <Offset>[
            Offset(0.47, heroY),
            Offset(0.08, 0.69),
            Offset(0.08, 0.31),
            Offset(0.47, 0.06),
            Offset(0.86, 0.31),
            Offset(0.86, 0.69),
          ];
        }
        return const <Offset>[
          Offset(0.50, 0.91),
          Offset(0.12, 0.75),
          Offset(0.12, 0.33),
          Offset(0.50, 0.12),
          Offset(0.88, 0.33),
          Offset(0.88, 0.75),
        ];
    }
  }

  static List<Offset> proceduralBetAnchors(
    Act0ShellTableVisualVariantV1 variant, {
    bool compactBottomDockClearance = false,
  }) {
    switch (variant) {
      case Act0ShellTableVisualVariantV1.classic:
        return _classicBetAnchors;
      case Act0ShellTableVisualVariantV1.refinedDev2:
        if (compactBottomDockClearance) {
          return const <Offset>[
            Offset(0.68, 0.64),
            Offset(0.067, 0.55),
            Offset(0.087, 0.45),
            Offset(0.50, 0.255),
            Offset(0.80, 0.39),
            Offset(0.84, 0.59),
          ];
        }
        return const <Offset>[
          Offset(0.50, 0.64),
          Offset(0.24, 0.64),
          Offset(0.26, 0.30),
          Offset(0.50, 0.255),
          Offset(0.74, 0.30),
          Offset(0.76, 0.64),
        ];
    }
  }

  static const List<Offset> _classicSeatAnchors = <Offset>[
    Offset(0.50, 0.90),
    Offset(0.08, 0.72),
    Offset(0.06, 0.36),
    Offset(0.50, 0.08),
    Offset(0.94, 0.36),
    Offset(0.92, 0.72),
  ];

  static const List<Offset> _classicBetAnchors = <Offset>[
    Offset(0.50, 0.75),
    Offset(0.055, 0.60),
    Offset(0.055, 0.50),
    Offset(0.50, 0.25),
    Offset(0.945, 0.50),
    Offset(0.945, 0.60),
  ];
}

/// Debug opt-in shared by the authored catalog and the F2 table preview.
class Act0NineSeatDebugScopeV1 extends InheritedWidget {
  const Act0NineSeatDebugScopeV1({
    super.key,
    this.enabled = tableNineSeatV1,
    required super.child,
  });

  static const tableNineSeatV1 = act0NineSeatDebugEnabledV1;
  final bool enabled;

  static bool enabledOf(BuildContext context) =>
      kDebugMode &&
      (context
              .dependOnInheritedWidgetOfExactType<Act0NineSeatDebugScopeV1>()
              ?.enabled ??
          tableNineSeatV1);

  @override
  bool updateShouldNotify(Act0NineSeatDebugScopeV1 oldWidget) =>
      enabled != oldWidget.enabled;
}

bool _isPostedBlindV1(Act0SeatBetStateV1? bet) =>
    bet != null && bet.kind == Act0SeatBetKindV1.post;

/// Nominal footprint of a seat plate on the registered R58 table, in
/// viewport pixels. Measured seat nodes are 72-84 x 33-49 and keep their
/// centre on the identity point, so a fixed box is a faithful, text-scale
/// independent stand-in that the renderer and the layout guard can share.
const act0R58PlateSizeV1 = Size(72, 36);

/// Footprint of a still unnamed blind chip (amount row plus stack icon).
const act0R58ChipSizeV1 = Size(30, 34);

/// The dealer puck is a fixed 18 px disc (`Act0SceneDealerPuckV1`).
const act0R58DealerSizeV1 = Size(18, 18);

/// Space the dealer-puck placement keeps clear around every chip anchor: the
/// widest action chip at large text (name, kind and amount).
const act0R58DealerChipBoxV1 = Size(48, 42);

/// The same for a posted blind (amount row and the owner name or stack icon).
const act0R58DealerBlindBoxV1 = Size(44, 32);

/// Footprint of a still unnamed action chip (stack icon, kind tag, amount).
const act0R58ActionChipSizeV1 = Size(30, 40);

/// R58 commitments whose anchor reads nearer another seat's plate than the
/// owner's own. The far seat's chips sit on the flanks beside the neighbours'
/// plates by design (blinds) or by the bet lane (bets, raises, calls, all-ins),
/// and a chip says only `0.5 BB` / `Bet 5 BB`, so position alone names the
/// wrong player. Those chips carry the owner's seat name in place of the stack
/// icon, so the chip is never taller than before (a blind: the name over the
/// amount; an action chip: the name over its kind tag over the amount). One
/// rule for every seat and bet kind, from real plate boxes; the renderer and
/// the layout guard both ask it with the anchors they actually use. No anchor
/// moves: sliding the ambiguous chips toward their own plate pushed 37 scene
/// widths off R58 (hero cards, street label), a name costs none.
Set<String> act0R58AmbiguousChipSeatsV1({
  required TableGeometryV1 geometry,
  required List<Act0SeatStateV1> seats,
  required List<Offset> chipAnchors,
  required List<Act0SeatBetStateV1?> bets,
}) {
  if (!geometry.masterTable) return const <String>{};
  Rect plate(int i) => Rect.fromCenter(
    center: Offset(
      geometry.seatIdentityPoint(i).dx * geometry.viewport.width,
      geometry.seatIdentityPoint(i).dy * geometry.viewport.height,
    ),
    width: act0R58PlateSizeV1.width,
    height: act0R58PlateSizeV1.height,
  );
  double gap(Rect a, Rect b) {
    final dx = a.left > b.right
        ? a.left - b.right
        : b.left > a.right
        ? b.left - a.right
        : 0.0;
    final dy = a.top > b.bottom
        ? a.top - b.bottom
        : b.top > a.bottom
        ? b.top - a.bottom
        : 0.0;
    return Offset(dx, dy).distance;
  }

  final named = <String>{};
  for (var i = 0; i < seats.length; i++) {
    final bet = bets[i];
    if (bet == null || seats[i].isFolded || !seats[i].isOccupied) continue;
    final size = _isPostedBlindV1(bet)
        ? act0R58ChipSizeV1
        : act0R58ActionChipSizeV1;
    final chip = Rect.fromCenter(
      center: Offset(
        chipAnchors[i].dx * geometry.viewport.width,
        chipAnchors[i].dy * geometry.viewport.height,
      ),
      width: size.width,
      height: size.height,
    );
    final own = gap(chip, plate(i));
    var other = double.infinity;
    for (var j = 0; j < seats.length; j++) {
      if (j == i || !seats[j].isOccupied) continue;
      other = math.min(other, gap(chip, plate(j)));
    }
    if (other <= own) named.add(seats[i].seatId);
  }
  return named;
}

bool _isSmallBlindPostV1(
  Act0SeatBetStateV1 bet, {
  required bool isSmallBlindSeat,
}) =>
    isSmallBlindSeat ||
    bet.label.toUpperCase() == 'SB' ||
    bet.amountLabel.trim().startsWith('0.5');

/// Applies the same registration, seat order, and visible-fact slots used by
/// the painter to every frame of a task before selecting the R58 plate.
/// Uncertified combinations retain their existing renderer.
bool _masterTableFitsV1(
  BuildContext context,
  Size viewport,
  Act0F7SceneSourceV1 source,
) => act0MasterTableRejectionReasonV1(context, viewport, source) == null;

@visibleForTesting
String? act0MasterTableRejectionReasonV1(
  BuildContext context,
  Size viewport,
  Act0F7SceneSourceV1 source,
) {
  const profile = act0R58MasterTableProfileV1;
  if (viewport.width < 350 ||
      viewport.height < 600 ||
      viewport.height < viewport.width) {
    return 'viewport:${viewport.width.toStringAsFixed(0)}x${viewport.height.toStringAsFixed(0)}';
  }
  final compat = act0F7SceneCompatibilityV1(source, profile: profile);
  if (!compat.canUsePng) {
    return 'compat:${compat.reasons.join(",")}';
  }
  final geometry = TableGeometryV1.registered(profile.register(viewport));
  final actualScale = MediaQuery.textScalerOf(context).scale(9) / 9;
  // Reserve the enlarged-text footprint up front within the usual range so
  // Decision and Feedback share the same camera even if text size changes.
  final scale = math.max(1.3, actualScale);
  final scaler = TextScaler.linear(scale);
  final usable = (Offset.zero & viewport).deflate(.5);
  final artWidth = geometry.referenceWidth;
  final heroWidth = artWidth * profile.heroCardWidth;
  final opponentWidth = artWidth * profile.opponentCardWidth;
  final boardWidth = artWidth * profile.boardCardWidth;

  // Keep card characters legible and keep the reserved space for the three
  // learning controls below the hero carrier in a compact viewport.
  if (heroWidth < 27 || boardWidth < 21 || scale > 1.75) {
    return 'scale_or_card_size:hero=${heroWidth.toStringAsFixed(1)},board=${boardWidth.toStringAsFixed(1)},scale=${scale.toStringAsFixed(2)}';
  }

  double textWidth(String value, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w800),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  String? reject(String variant, Act0TableStateV1 table) {
    final seats = _visualSeatOrder(table.seats);
    final price = table.toCallLabel.trim().isNotEmpty;
    final board = table.boardCards.length;
    final far = seats[3];
    final farRevealedHeadsUp =
        far.isOccupied &&
        far.isInHand &&
        !far.isFolded &&
        far.cardsVisibleMode == Act0CardsVisibleModeV1.faceUp &&
        far.holeCards.length == 2 &&
        seats[2].isFolded &&
        seats[4].isFolded &&
        seats.where((s) => s.isOccupied && s.isInHand && !s.isFolded).length ==
            2;
    final geometryBoxes = <(String, Rect)>[];
    String? add(String name, Offset center, double width, double height) {
      final bounds = Rect.fromCenter(
        center: center,
        width: width,
        height: height,
      );
      if (!usable.contains(bounds.topLeft) ||
          !usable.contains(bounds.bottomRight)) {
        return '$variant:oob:$name';
      }
      for (final (otherName, other) in geometryBoxes) {
        if (bounds.overlaps(other)) {
          return '$variant:overlap:$name<->$otherName';
        }
      }
      geometryBoxes.add((name, bounds));
      return null;
    }

    Offset viewportPoint(Offset normalized) =>
        Offset(normalized.dx * viewport.width, normalized.dy * viewport.height);

    final chipAnchors = [
      for (final seat in seats)
        geometry.commitmentPoint(
          seats.indexOf(seat),
          farRevealedHeadsUp: farRevealedHeadsUp,
          bet: seat.bet,
          isSmallBlindSeat: seat.isSmallBlind,
        ),
    ];
    final namedOwners = act0R58AmbiguousChipSeatsV1(
      geometry: geometry,
      seats: seats,
      chipAnchors: chipAnchors,
      bets: [for (final seat in seats) seat.bet],
    );
    for (var i = 0; i < seats.length; i++) {
      final seat = seats[i];
      final hero = seat.isHero;
      final live = seat.isOccupied && seat.isInHand && !seat.isFolded;
      final visible = hero ? table.heroCards : seat.holeCards;
      if (visible.isNotEmpty &&
          (hero ||
              (live && seat.cardsVisibleMode != Act0CardsVisibleModeV1.none))) {
        final back =
            !hero && seat.cardsVisibleMode == Act0CardsVisibleModeV1.faceDown;
        final cardWidth = hero ? heroWidth : opponentWidth;
        final pairGap =
            4 * cardWidth / (back ? 22 : Act0ShellTokensV1.heroCardWidth);
        final ratio = back
            ? 1.16
            : Act0ShellTokensV1.heroCardHeight /
                  Act0ShellTokensV1.heroCardWidth;
        final center = geometry.map(
          geometry.holeCardsAnchor(
            i,
            revealedOpponent: !hero && !back,
            hasPrice: price,
          ),
        );
        if (!hero && !back) {
          // Exposed cards need more clearance than the small card backs.
          // Reserve the stacked identity and its action marker on that seat.
          final plate = viewportPoint(geometry.seatIdentityPoint(i));
          final plateHeight = 10 + 34 * scale;
          if ((center.dy - plate.dy).abs() <
              (plateHeight + cardWidth * ratio) / 2 + 2) {
            return '$variant:revealed_plate_clearance:slot$i';
          }
        }
        if (add(
              'cards_$i',
              center,
              visible.length * cardWidth + (visible.length - 1) * pairGap,
              cardWidth * ratio,
            )
            case final err?) {
          return err;
        }
      }
      // The puck is measured at its real size and place, like the chips.
      if (seat.isDealerButton) {
        final dealerError = add(
          'dealer_$i',
          geometry.dealerCenter(i),
          act0R58DealerSizeV1.width,
          act0R58DealerSizeV1.height,
        );
        if (dealerError != null) return dealerError;
      }
      if (seat.bet case final bet? when !seat.isFolded) {
        // A chip that names its seat swaps its stack icon for the owner tag
        // (blind: the tag is the whole label; action chip: owner tag above the
        // kind tag), so it is never taller than the unnamed chip; only its
        // width can grow with the seat name.
        final owner = namedOwners.contains(seat.seatId) ? seat.seatLabel : '';
        final blind = _isPostedBlindV1(bet);
        final tall = !blind;
        final center = viewportPoint(
          geometry.commitmentPoint(
            i,
            farRevealedHeadsUp: farRevealedHeadsUp,
            bet: bet,
            isSmallBlindSeat: seat.isSmallBlind,
          ),
        );
        final width = math.max(
          math.max(
            textWidth(bet.amountLabel, 7.8),
            blind ? 13.0 : textWidth(bet.label, 6.1) + 8,
          ),
          owner.isEmpty
              ? 0.0
              : textWidth(owner, act0ChipOwnerTagFontSizeV1) + 8,
        );
        if (add(
              'bet_$i(${bet.label}:${bet.amountLabel})',
              center,
              width + 12,
              (tall ? 22 + 14 * scale : 19 + 8 * scale),
            )
            case final err?) {
          return err;
        }
      }
    }
    if (board > 0) {
      final gap = boardWidth * 5 / Act0ShellTokensV1.boardCardWidth;
      final center = geometry.map(profile.boardAnchor);
      for (var i = 0; i < board; i++) {
        if (add(
              'board_$i',
              center.translate((i - 2) * (boardWidth + gap), 0),
              boardWidth,
              boardWidth * 43 / 31,
            )
            case final err?) {
          return err;
        }
      }
    }
    final pot = act0RuntimeLocalizedPotLabelV1(context, table.potLabel);
    final call = act0RuntimeLocalizedToCallLabelV1(context, table.toCallLabel);
    final potTextWidth = textWidth(pot, 9.6) + 16;
    final callTextWidth = textWidth(call, 9.6) + 16;
    final potWidth = potTextWidth + (price ? callTextWidth + 5 : 0);
    final potLane = geometry.potLaneWidth(price);
    final statLane = price ? (potLane - 5) / 2 : potLane;
    final wraps =
        potTextWidth > statLane || (price && callTextWidth > statLane);
    if (add(
          'pot($pot|$call)',
          geometry.map(profile.potAnchor),
          math.min(potWidth, potLane),
          8 + (wraps ? 24 : 12) * scale,
        )
        case final err?) {
      return err;
    }
    final ordinary = table.centerLabel.trim();
    final hasCue =
        ordinary.isNotEmpty &&
        ordinary != 'Blinds posted' &&
        ordinary != 'Action on hero';
    final cueOffset =
        !geometry.masterTable &&
            board == 0 &&
            hasCue &&
            far.bet?.kind == Act0SeatBetKindV1.post
        ? 15.0
        : 0.0;
    if (add(
          'street',
          geometry.map(profile.streetAnchor).translate(0, cueOffset),
          textWidth(
            act0RuntimeLocalizedStreetLabelV1(
              context,
              table.streetLabel,
            ).toUpperCase(),
            8.5,
          ),
          9 * scale,
        )
        case final err?) {
      return err;
    }
    if (hasCue || table.focusCalloutLabel.trim().isNotEmpty) {
      final clue = table.focusCalloutLabel.trim().isEmpty
          ? ordinary
          : table.focusCalloutLabel;
      final width =
          textWidth(act0RuntimeLocalizedCenterLabelV1(context, clue), 8.8) + 16;
      final maxWidth = artWidth * .245;
      if (add(
            'clue($clue)',
            geometry.map(profile.clueAnchor).translate(0, cueOffset),
            math.min(width, maxWidth),
            (width > maxWidth ? 17.6 : 8.8) * scale + 8,
          )
          case final err?) {
        return err;
      }
    }
    return null;
  }

  for (final entry in source.tables.entries) {
    if (reject(entry.key, entry.value) case final err?) return err;
  }
  return null;
}
