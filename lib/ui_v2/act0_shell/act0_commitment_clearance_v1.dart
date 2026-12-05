import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:poker_analyzer/ui_v2/act0_shell/act0_scene_depth_v1.dart';

/// Pixel footprints used to keep a bet off the plates on the procedural
/// (academy fallback) table.
///
/// The fallback table is a fixed-size set of plates on a felt that shrinks with
/// the viewport, so on a narrow phone the normalized chip ring lands on the
/// plate it belongs to (HJ at 375/350, SB/BB at 320) and the plate, which is
/// painted after the chip, hides the amount. Plate and chip sizes do not scale
/// with the table, so the clearance has to be solved in pixels.
///
/// Two sizes per object, both pinned against the real render by
/// `act0_commitment_clearance_v1_test`:
///   * `Typical*` is what the object normally measures. It only decides
///     whether a chip's amount is hidden, so a chip that already reads is never
///     touched.
///   * `Max*` is the largest it is ever drawn. A new spot is chosen against
///     these, so the result is clear whatever the plate currently shows.
const Size act0CommitmentSeatTypicalV1 = Size(68, 52);
const Size act0CommitmentSeatMaxV1 = Size(74, 62);
const Size act0CommitmentHeroTypicalV1 = Size(86, 88);
const Size act0CommitmentHeroMaxV1 = Size(90, 94);
const Size act0CommitmentChipTypicalV1 = Size(26, 30);

/// The cards an opponent's seat draws above its plate. They are part of what
/// hides a chip, and the column grows with them: no cards is a bare plate,
/// face-down cards measure 73 x 61 and face-up cards 69 x 74.
enum Act0CommitmentSeatCardsV1 { none, faceDown, faceUp }

const Size act0CommitmentSeatFaceDownTypicalV1 = Size(73, 61);
const Size act0CommitmentSeatFaceUpTypicalV1 = Size(69, 74);
const Size act0CommitmentChipMaxV1 = Size(44, 42);

/// How far the marker cluster (dealer button, blind and aggressor badges)
/// reaches past the plate edge it hangs from. Chips avoid it too.
const double act0CommitmentMarkerSpanV1 = 36;

/// The hero's footprint above includes the hole cards, which the table only
/// draws in some scenes (a hero without cards is an 88 x 38 plate at 1.3x text).
/// When there are no cards, who a chip belongs to is read from the plate alone,
/// so the ownership test measures the centre of the footprint.
const double act0CommitmentHeroPlateHeightV1 = 40;

/// What the centre info card (board, pot and price pills) reserves when a new
/// spot is chosen: its visible content, not its layout box.
const double act0CommitmentCentreHalfWidthV1 = 70;
const double act0CommitmentCentreTopFractionV1 = 0.27;
const double act0CommitmentCentreBottomFractionV1 = 0.73;

/// The board row is wider than the pills: each card is 30 px wide on a 35 px
/// pitch, so a river board reaches 85 px either side of the centre. It sits
/// within 6 px of the felt's centre line whatever the table size (the street
/// label above it comes and goes), 42 px tall, so the row is reserved 54 px
/// tall around that line.
const double act0CommitmentBoardCardPitchV1 = 35;
const double act0CommitmentBoardCardGapV1 = 5;
const double act0CommitmentBoardRowHeightV1 = 54;

/// A chip is also moved when this share of its body lies on the board row: a
/// card that hides under a chip loses its rank and suit. A chip tucked under a
/// plate is not moved: the plate is painted after the chip, so the stack
/// amount stays on top.
const double act0CommitmentBoardCoverShareV1 = 0.05;

/// A chip is moved only when one plate hides at least this share of its amount.
/// A plate that only grazes a chip leaves the amount readable and is left alone,
/// so the ring keeps its accepted look wherever it already works.
const double act0CommitmentHiddenShareV1 = 0.5;

/// The lower share of a chip that carries its amount.
const double act0CommitmentAmountShareV1 = 0.45;

const double _gap = 2;
const double _slide = 6;

/// How much nearer its own plate a chip must be than any other plate to name
/// its owner by position alone.
const double _ownerMargin = 3;

/// The cleared commitment anchors plus the seats whose chip must carry its
/// owner's name because the only free spot is nearer to another plate.
@immutable
class Act0ClearedCommitmentsV1 {
  const Act0ClearedCommitmentsV1({
    required this.anchors,
    required this.ownerLabelled,
  });

  final List<Act0SceneCommitmentAnchorV1> anchors;
  final Set<String> ownerLabelled;
}

/// Moves every commitment that sits on a seat plate to the nearest free spot
/// beside its own seat.
///
/// One rule, no per-seat or per-task exceptions:
///   * a commitment whose ring anchor is not hidden by a plate (see
///     [act0CommitmentHiddenShareV1]) is returned unchanged;
///   * otherwise candidates are placed against the edges and corners of the
///     owner's own footprint, and the one closest to the ring anchor that
///     overlaps no plate, no centre card, no earlier commitment and stays on
///     the table wins; if none is free the least overlapping one wins;
///   * the result depends only on the table size and the seat layout, never on
///     which seats currently hold a bet, so a chip never jumps when another
///     seat bets.
///
/// [seatCards] says which cards each opponent seat draws above its plate;
/// they hide a chip like the plate does.
///
/// [heroCardsShown] says whether the table draws the hero's hole cards: they
/// belong to the hero, so a chip beside them reads as the hero's. Without
/// them only the plate counts.
///
/// Owners, seat anchors, camera and the commitment ring itself are untouched;
/// only the point a chip is drawn at can change.
Act0ClearedCommitmentsV1 act0ClearCommitmentAnchorsV1({
  required List<Act0SceneCommitmentAnchorV1> anchors,
  required List<Offset> seatCentres,
  required List<bool> heroFlags,
  required List<bool> markerOnLeft,
  required Size table,
  double inset = 0,
  bool heroCardsShown = true,
  List<Act0CommitmentSeatCardsV1>? seatCards,
  int boardCards = 0,
  Offset centreShift = Offset.zero,
}) {
  assert(anchors.length == seatCentres.length);
  assert(anchors.length == heroFlags.length);
  assert(anchors.length == markerOnLeft.length);
  assert(seatCards == null || seatCards.length == anchors.length);
  if (table.isEmpty) {
    return Act0ClearedCommitmentsV1(anchors: anchors, ownerLabelled: const {});
  }

  Act0CommitmentSeatCardsV1 cardsOf(int i) =>
      seatCards?[i] ?? Act0CommitmentSeatCardsV1.none;
  List<Rect> plates(Size Function(int) sizeOf) => <Rect>[
    for (var i = 0; i < seatCentres.length; i++)
      Rect.fromCenter(
        center: Offset(
          table.width * seatCentres[i].dx,
          table.height * seatCentres[i].dy,
        ),
        width: sizeOf(i).width,
        height: sizeOf(i).height,
      ),
  ];
  // Typical only ever grows with the cards, so a seat without them keeps the
  // footprint every accepted layout was calibrated on.
  final typicalPlates = plates(
    (i) => heroFlags[i]
        ? act0CommitmentHeroTypicalV1
        : switch (cardsOf(i)) {
            Act0CommitmentSeatCardsV1.none => act0CommitmentSeatTypicalV1,
            Act0CommitmentSeatCardsV1.faceDown =>
              act0CommitmentSeatFaceDownTypicalV1,
            Act0CommitmentSeatCardsV1.faceUp =>
              act0CommitmentSeatFaceUpTypicalV1,
          },
  );
  final maxPlates = plates(
    (i) => heroFlags[i] ? act0CommitmentHeroMaxV1 : act0CommitmentSeatMaxV1,
  );
  // The marker strip hanging off each plate. Markers come and go with the
  // hand, so a chip prefers to stay off the strip but may use it when the
  // table has no other room.
  final strips = <Rect>[
    for (var i = 0; i < maxPlates.length; i++)
      markerOnLeft[i]
          ? Rect.fromLTRB(
              maxPlates[i].left - act0CommitmentMarkerSpanV1,
              maxPlates[i].top,
              maxPlates[i].left,
              maxPlates[i].bottom,
            )
          : Rect.fromLTRB(
              maxPlates[i].right,
              maxPlates[i].top,
              maxPlates[i].right + act0CommitmentMarkerSpanV1,
              maxPlates[i].bottom,
            ),
  ];
  // [centreShift] is where the centre column really sits: the table moves it
  // for the repair callout and, on the emergency table, off the plates. Bets
  // are placed against that column, not against its unshifted home.
  final centre = Rect.fromLTRB(
    table.width / 2 - act0CommitmentCentreHalfWidthV1,
    table.height * act0CommitmentCentreTopFractionV1,
    table.width / 2 + act0CommitmentCentreHalfWidthV1,
    table.height * act0CommitmentCentreBottomFractionV1,
  ).shift(centreShift);
  // The board is laid out in the felt, which sits `inset` inside the rim, so
  // its centre line is the felt's, not the box's.
  final boardRow = boardCards <= 0
      ? Rect.zero
      : Rect.fromCenter(
          center: Offset(table.width / 2 - inset, table.height / 2 - inset),
          width:
              boardCards * act0CommitmentBoardCardPitchV1 -
              act0CommitmentBoardCardGapV1,
          height: act0CommitmentBoardRowHeightV1,
        ).shift(centreShift);
  // Positions are laid out in the felt box, which sits `inset` inside the rim.
  // A chip may use the rim but must stay on the table.
  final bounds = Rect.fromLTWH(-inset, -inset, table.width, table.height);

  Rect chipAt(Offset c, Size size) =>
      Rect.fromCenter(center: c, width: size.width, height: size.height);
  double overlapOf(Rect r, Iterable<Rect> others) {
    var total = 0.0;
    for (final o in others) {
      final i = r.intersect(o.inflate(_gap));
      if (i.width > 0 && i.height > 0) total += i.width * i.height;
    }
    return total;
  }

  // A chip names its owner by position when its own plate is the nearest one.
  double gapBetween(Rect a, Rect b) {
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

  // [margin] is how much nearer its own plate a chip must be. A chip that is
  // kept where it already read (accepted geometry) is named only when a
  // stranger's plate is strictly nearer, so naming never widens a chip that
  // sits correctly beside its owner.
  bool namesStranger(Rect chipRect, int owner, {double margin = _ownerMargin}) {
    final full = maxPlates[owner];
    final ownPlate = heroFlags[owner] && !heroCardsShown
        ? Rect.fromCenter(
            center: full.center,
            width: full.width,
            height: act0CommitmentHeroPlateHeightV1,
          )
        : full;
    final ownGap = gapBetween(chipRect, ownPlate);
    for (var j = 0; j < maxPlates.length; j++) {
      if (j == owner) continue;
      if (ownGap + margin > gapBetween(chipRect, maxPlates[j])) {
        return true;
      }
    }
    return false;
  }

  bool lexLess(List<double> a, List<double> b) {
    for (var k = 0; k < a.length; k++) {
      if (a[k] != b[k]) return a[k] < b[k];
    }
    return false;
  }

  final labelled = <String>{};
  final bases = <Offset>[
    for (final a in anchors)
      Offset(table.width * a.anchor.dx, table.height * a.anchor.dy),
  ];
  // The amount is the bottom of the chip, so that is what a plate must not
  // hide.
  // The largest share of the amount that one plate covers when the chip's
  // centre is at [base].
  double hiddenShare(Offset base) {
    final seen = chipAt(base, act0CommitmentChipTypicalV1);
    final amount = Rect.fromLTRB(
      seen.left,
      seen.top + seen.height * (1 - act0CommitmentAmountShareV1),
      seen.right,
      seen.bottom,
    );
    var worst = 0.0;
    for (final r in typicalPlates) {
      final i = amount.intersect(r);
      if (i.width > 0 && i.height > 0) {
        final share = i.width * i.height / (amount.width * amount.height);
        if (share > worst) worst = share;
      }
    }
    return worst;
  }

  // The share of the chip's body that lies on the dealt board. A chip whose
  // amount is clear of every plate can still sit on a board card.
  double boardShare(Offset base) {
    if (boardCards <= 0) return 0.0;
    final body = chipAt(base, act0CommitmentChipTypicalV1);
    final i = body.intersect(boardRow);
    return i.width > 0 && i.height > 0
        ? i.width * i.height / (body.width * body.height)
        : 0.0;
  }

  // What staying put costs: the share of the amount a plate hides plus the
  // share of the chip lying on the board.
  double unreadable(Offset base) => hiddenShare(base) + boardShare(base);

  bool hidden(Offset base) =>
      hiddenShare(base) >= act0CommitmentHiddenShareV1 ||
      boardShare(base) >= act0CommitmentBoardCoverShareV1;

  final isHidden = [for (final b in bases) hidden(b)];
  // A chip that already reads stays where it is, and the chips that have to
  // move treat it as taken.
  final placed = <Rect>[
    for (var i = 0; i < bases.length; i++)
      if (!isHidden[i]) chipAt(bases[i], act0CommitmentChipMaxV1),
  ];
  final result = <Act0SceneCommitmentAnchorV1>[];
  for (var i = 0; i < anchors.length; i++) {
    final base = bases[i];
    var best = base;
    final covered = isHidden[i];
    if (covered) {
      final chip = act0CommitmentChipMaxV1;
      final own = maxPlates[i];
      final hard = <Rect>[...maxPlates, centre, if (boardCards > 0) boardRow];
      final soft = <Rect>[...strips];
      final towardCentre = own.center.dx < table.width / 2 ? 1.0 : -1.0;
      double reach(double edge, double dir) =>
          edge + dir * (_gap + chip.width / 2);
      final inwardStrip = markerOnLeft[i] == (towardCentre < 0);
      final xs = <double>[
        own.center.dx,
        own.center.dx + towardCentre * (own.width / 2 - chip.width / 2),
        own.center.dx - towardCentre * (own.width / 2 - chip.width / 2),
        reach(towardCentre > 0 ? own.right : own.left, towardCentre),
        reach(towardCentre > 0 ? own.left : own.right, -towardCentre),
        if (inwardStrip)
          reach(
            (towardCentre > 0 ? own.right : own.left) +
                towardCentre * act0CommitmentMarkerSpanV1,
            towardCentre,
          ),
      ];
      // From the spot just above the plate to the spot just below it, in
      // steps: beside the plate there is room to slide up or down off a marker.
      final ys = <double>[
        for (
          var y = own.top - _gap - chip.height / 2;
          y <= own.bottom + _gap + chip.height / 2 + 0.1;
          y += _slide
        )
          y,
      ];
      // Among spots no plate or centre card touches, the order is: touches no
      // other chip, names its owner by position, then stays off the marker strip, then
      // is nearest the ring spot. If every free spot is nearer to a stranger
      // the chip is named instead; with no free spot the least overlapped
      // plate spot is kept.
      Offset? free;
      List<double>? freeKey;
      var freeAmbiguous = false;
      Offset? least;
      var leastOverlap = double.infinity;
      for (final x in xs) {
        for (final y in ys) {
          final c = Offset(x, y);
          final r = chipAt(c, chip);
          if (r.overlaps(own.inflate(_gap - 0.5))) continue;
          final inside =
              r.left >= bounds.left &&
              r.top >= bounds.top &&
              r.right <= bounds.right &&
              r.bottom <= bounds.bottom;
          final hardOverlap = overlapOf(r, hard) + (inside ? 0 : 1e4);
          final chipOverlap = overlapOf(r, placed);
          final softOverlap = overlapOf(r, soft);
          final distance = (c - base).distance;
          final ambiguous = namesStranger(r, i);
          if (hardOverlap == 0) {
            final key = <double>[
              chipOverlap,
              ambiguous ? 1 : 0,
              softOverlap > 0 ? 1 : 0,
              softOverlap,
              distance,
            ];
            if (freeKey == null || lexLess(key, freeKey)) {
              free = c;
              freeKey = key;
              freeAmbiguous = ambiguous;
            }
          }
          // Last resort: a marker is covered before a plate is.
          final cost = hardOverlap + chipOverlap * 0.3 + softOverlap * 0.5;
          if (least == null ||
              cost < leastOverlap ||
              (cost == leastOverlap && distance < (least - base).distance)) {
            least = c;
            leastOverlap = cost;
          }
        }
      }
      // With no free spot the least overlapped one is only worth moving to if
      // it hides less of the amount than staying does.
      best =
          free ??
          (least != null && unreadable(least) < unreadable(base)
              ? least
              : base);
      if (free == null || freeAmbiguous) labelled.add(anchors[i].seatId);
    } else if (namesStranger(
      chipAt(base, act0CommitmentChipMaxV1),
      i,
      margin: -_gap,
    )) {
      labelled.add(anchors[i].seatId);
    }
    if (covered) placed.add(chipAt(best, act0CommitmentChipMaxV1));
    result.add(
      Act0SceneCommitmentAnchorV1(
        seatId: anchors[i].seatId,
        anchor: Offset(best.dx / table.width, best.dy / table.height),
      ),
    );
  }
  return Act0ClearedCommitmentsV1(anchors: result, ownerLabelled: labelled);
}

/// Emergency table only: a seat plate is drawn after the board, so a plate that
/// reaches a board card's rank/suit corner hides it. The plates are fixed-size
/// while the felt shrinks with the phone (and plates widen with large text), so
/// at 375 x 1.3 the centre column (street, board, pot) meets the plates that
/// flank it. One general rule, by size and not by scene: move the whole centre
/// column by the smallest offset (sideways or down, within a small budget)
/// after which no plate envelope touches any dealt card's corner. Seats, card
/// size, card order and the registered table never move.
const double act0BoardCornerWidthShareV1 = 0.55;
const double act0BoardCornerHeightShareV1 = 0.5;
const double act0BoardPlateWidthV1 = 56; // widest plate measured at 1.3 x text
const double act0BoardPlateHeightV1 = 28.5;
const double act0BoardRowHeightUncertaintyV1 = 6; // content-dependent drift
const double act0BoardClearanceMarginV1 = 1.5;
const double act0BoardClearanceMaxSideV1 = 36;
const double act0BoardClearanceMaxDownV1 = 20;

Offset act0BoardCornerClearanceV1({
  required Size table,
  required double inset,
  required List<Offset> seatCentres,
  required List<bool> heroFlags,
  required List<Act0CommitmentSeatCardsV1> seatCards,
  required int boardCards,
  required double textScale,
  // Where the centre column already sits (the repair-callout lane), so the
  // search starts from the real board, not the unshifted one.
  Offset baseShift = Offset.zero,
}) {
  if (boardCards <= 0) return Offset.zero;
  // Constants were measured at 1.3 x text; plates scale with the text.
  final k = (textScale / 1.3).clamp(1.0, 1.15);
  final plates = <Rect>[];
  for (var i = 0; i < seatCentres.length; i++) {
    if (heroFlags[i]) continue;
    final c = Offset(
      table.width * seatCentres[i].dx,
      table.height * seatCentres[i].dy,
    );
    final nodeHeight =
        switch (seatCards[i]) {
          Act0CommitmentSeatCardsV1.none => act0CommitmentSeatTypicalV1.height,
          Act0CommitmentSeatCardsV1.faceDown =>
            act0CommitmentSeatFaceDownTypicalV1.height,
          Act0CommitmentSeatCardsV1.faceUp =>
            act0CommitmentSeatFaceUpTypicalV1.height,
        } *
        k;
    final bottom = c.dy + nodeHeight / 2;
    plates.add(
      Rect.fromLTRB(
        c.dx - act0BoardPlateWidthV1 * k / 2,
        bottom - act0BoardPlateHeightV1 * k,
        c.dx + act0BoardPlateWidthV1 * k / 2,
        bottom,
      ).inflate(act0BoardClearanceMarginV1),
    );
  }
  final cx = table.width / 2 - inset;
  final cy = table.height / 2 - inset;
  final rowWidth =
      boardCards * act0CommitmentBoardCardPitchV1 -
      act0CommitmentBoardCardGapV1;
  const cardWidth =
      act0CommitmentBoardCardPitchV1 - act0CommitmentBoardCardGapV1;
  const cardHeight = 42.0;
  double cornerOverlap(Offset extra) {
    final shift = baseShift + extra;
    var worst = 0.0;
    for (var n = 0; n < boardCards; n++) {
      final left =
          cx - rowWidth / 2 + n * act0CommitmentBoardCardPitchV1 + shift.dx;
      // The row's vertical position drifts a few px with the centre content.
      final topLow = cy - cardHeight / 2 - act0BoardRowHeightUncertaintyV1;
      final topHigh = cy - cardHeight / 2 + act0BoardRowHeightUncertaintyV1;
      final corner = Rect.fromLTRB(
        left,
        topLow + shift.dy,
        left + cardWidth * act0BoardCornerWidthShareV1,
        topHigh + cardHeight * act0BoardCornerHeightShareV1 + shift.dy,
      );
      for (final p in plates) {
        final i = corner.intersect(p);
        if (i.width > 0 && i.height > 0) {
          final a = i.width * i.height;
          if (a > worst) worst = a;
        }
      }
    }
    return worst;
  }

  if (cornerOverlap(Offset.zero) <= 0) return Offset.zero;
  Offset? best;
  var bestCost = double.infinity;
  var least = Offset.zero;
  var leastOverlap = cornerOverlap(Offset.zero);
  for (var dy = 0.0; dy <= act0BoardClearanceMaxDownV1; dy += 2) {
    for (
      var dx = -act0BoardClearanceMaxSideV1;
      dx <= act0BoardClearanceMaxSideV1;
      dx += 2
    ) {
      final o = Offset(dx, dy);
      final overlap = cornerOverlap(o);
      final cost = dx.abs() + dy * 1.2;
      if (overlap <= 0 && cost < bestCost) {
        best = o;
        bestCost = cost;
      }
      if (overlap < leastOverlap) {
        leastOverlap = overlap;
        least = o;
      }
    }
  }
  return best ?? least;
}
