import 'dart:ui';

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
const Size act0CommitmentChipMaxV1 = Size(40, 42);

/// How far the marker cluster (dealer button, blind and aggressor badges)
/// reaches past the plate edge it hangs from. Chips avoid it too.
const double act0CommitmentMarkerSpanV1 = 36;

/// What the centre info card (board, pot and price pills) reserves when a new
/// spot is chosen: its visible content, not its layout box.
const double act0CommitmentCentreHalfWidthV1 = 70;
const double act0CommitmentCentreTopFractionV1 = 0.27;
const double act0CommitmentCentreBottomFractionV1 = 0.73;

/// A chip is moved only when one plate hides at least this share of its amount.
/// A plate that only grazes a chip leaves the amount readable and is left alone,
/// so the ring keeps its accepted look wherever it already works.
const double act0CommitmentHiddenShareV1 = 0.5;

/// The lower share of a chip that carries its amount.
const double act0CommitmentAmountShareV1 = 0.45;

const double _gap = 2;
const double _slide = 6;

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
/// Owners, seat anchors, camera and the commitment ring itself are untouched;
/// only the point a chip is drawn at can change.
List<Act0SceneCommitmentAnchorV1> act0ClearCommitmentAnchorsV1({
  required List<Act0SceneCommitmentAnchorV1> anchors,
  required List<Offset> seatCentres,
  required List<bool> heroFlags,
  required List<bool> markerOnLeft,
  required Size table,
  double inset = 0,
}) {
  assert(anchors.length == seatCentres.length);
  assert(anchors.length == heroFlags.length);
  assert(anchors.length == markerOnLeft.length);
  if (table.isEmpty) return anchors;

  List<Rect> plates(Size seat, Size hero) => <Rect>[
    for (var i = 0; i < seatCentres.length; i++)
      Rect.fromCenter(
        center: Offset(
          table.width * seatCentres[i].dx,
          table.height * seatCentres[i].dy,
        ),
        width: (heroFlags[i] ? hero : seat).width,
        height: (heroFlags[i] ? hero : seat).height,
      ),
  ];
  final typicalPlates = plates(
    act0CommitmentSeatTypicalV1,
    act0CommitmentHeroTypicalV1,
  );
  final maxPlates = plates(act0CommitmentSeatMaxV1, act0CommitmentHeroMaxV1);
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
  final centre = Rect.fromLTRB(
    table.width / 2 - act0CommitmentCentreHalfWidthV1,
    table.height * act0CommitmentCentreTopFractionV1,
    table.width / 2 + act0CommitmentCentreHalfWidthV1,
    table.height * act0CommitmentCentreBottomFractionV1,
  );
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

  final placed = <Rect>[];
  final result = <Act0SceneCommitmentAnchorV1>[];
  for (var i = 0; i < anchors.length; i++) {
    final base = Offset(
      table.width * anchors[i].anchor.dx,
      table.height * anchors[i].anchor.dy,
    );
    var best = base;
    // The amount is the bottom of the chip, so that is what a plate must not
    // hide.
    final seen = chipAt(base, act0CommitmentChipTypicalV1);
    final amount = Rect.fromLTRB(
      seen.left,
      seen.top + seen.height * (1 - act0CommitmentAmountShareV1),
      seen.right,
      seen.bottom,
    );
    final covered = typicalPlates.any((r) {
      final i = amount.intersect(r);
      return i.width > 0 &&
          i.height > 0 &&
          i.width * i.height >=
              act0CommitmentHiddenShareV1 * amount.width * amount.height;
    });
    if (covered) {
      final chip = act0CommitmentChipMaxV1;
      final own = maxPlates[i];
      final hard = <Rect>[...maxPlates, centre, ...placed];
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
      // Tier 0 avoids plates and markers; tier 1 avoids plates only; the
      // fallback keeps the least overlapped plate spot.
      final tierBest = <Offset?>[null, null];
      final tierDistance = <double>[double.infinity, double.infinity];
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
          final softOverlap = overlapOf(r, soft);
          final distance = (c - base).distance;
          if (hardOverlap == 0) {
            // Tier 1 ranks by how little of a marker it covers first.
            final tier = softOverlap == 0 ? 0 : 1;
            final rank = tier == 0 ? distance : softOverlap * 1e3 + distance;
            if (rank < tierDistance[tier]) {
              tierBest[tier] = c;
              tierDistance[tier] = rank;
            }
          }
          // Last resort: a marker is covered before a plate is.
          final cost = hardOverlap + softOverlap * 0.5;
          if (least == null ||
              cost < leastOverlap ||
              (cost == leastOverlap && distance < (least - base).distance)) {
            least = c;
            leastOverlap = cost;
          }
        }
      }
      best = tierBest[0] ?? tierBest[1] ?? least ?? base;
    }
    placed.add(chipAt(best, act0CommitmentChipMaxV1));
    result.add(
      Act0SceneCommitmentAnchorV1(
        seatId: anchors[i].seatId,
        anchor: Offset(best.dx / table.width, best.dy / table.height),
      ),
    );
  }
  return result;
}
