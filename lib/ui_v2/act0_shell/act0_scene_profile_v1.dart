import 'dart:convert';
import 'package:flutter/material.dart';
import 'act0_club_night_tokens_v1.dart';
import 'act0_shell_state_v1.dart';

/// Owner-restored presentation only; explicit false retains procedural rollback.
/// It never selects a task or changes learner state.
const kAct0F7TableScenePreview = bool.fromEnvironment(
  'SHARKY_F7_TABLE_SCENE_PREVIEW',
  defaultValue: true,
);

const kAct0R58MasterTable = bool.fromEnvironment(
  'SHARKY_R58_MASTER_TABLE',
  defaultValue: true,
);

enum Act0SceneFramingV1 { fitted, masterTable }

enum Act0SceneActorOwnershipV1 { independentLayers, bakedIntoPlate }

/// One approved image and its registration. All points/regions use normalized
/// *original image* coordinates, never canonical-table or screen coordinates.
@immutable
class Act0SceneProfileV1 {
  const Act0SceneProfileV1({
    required this.id,
    required this.assetPath,
    required this.sourceSize,
    required this.tableBoundary,
    required this.feltSafeRegion,
    required this.seatAnchorsFromHero,
    required this.betAnchorsFromHero,
    required this.holeCardAnchorsFromHero,
    required this.dealerAnchorsFromHero,
    required this.heroCardWidth,
    required this.opponentCardWidth,
    required this.boardCardWidth,
    this.heroCardTilt = 0,
    required this.boardAnchor,
    required this.potAnchor,
    required this.streetAnchor,
    required this.clueAnchor,
    required this.heroAnchor,
    required this.uiExclusionZones,
    required this.actorOwnership,
    required this.supportsFoldedSeatedPlayers,
    required this.supportsEmptySeats,
    this.framing = Act0SceneFramingV1.fitted,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.topCenter,
    this.controlShelfTop,
    this.headerScrimBottom,
  });

  final String id, assetPath;
  final Size sourceSize;
  final Act0SceneFramingV1 framing;
  final BoxFit fit;
  final Alignment alignment;
  final List<Offset> tableBoundary;
  final Rect feltSafeRegion;

  /// Clockwise source seat order, rotated so Hero is index zero. Identity is
  /// still resolved by the existing canonical seat-order owner in the Runner.
  final List<Offset> seatAnchorsFromHero, betAnchorsFromHero;
  final List<Offset> holeCardAnchorsFromHero, dealerAnchorsFromHero;

  /// Card widths are fractions of original image width. Existing card widgets
  /// retain their aspect and source state; text/labels are not scaled with art.
  final double heroCardWidth, opponentCardWidth, boardCardWidth, heroCardTilt;
  final Offset heroAnchor, boardAnchor, potAnchor, streetAnchor, clueAnchor;
  final List<Rect> uiExclusionZones;
  final Act0SceneActorOwnershipV1 actorOwnership;
  final bool supportsFoldedSeatedPlayers, supportsEmptySeats;

  /// Optional image-y limits for the learning surface. The control shelf may
  /// rise to [controlShelfTop] (below the baked Hero hands); a legibility scrim
  /// behind the prompt fades out by [headerScrimBottom]. Neither repaints art.
  final double? controlShelfTop, headerScrimBottom;

  double get sourceAspect => sourceSize.width / sourceSize.height;
  bool get paintsIndependentActors =>
      actorOwnership == Act0SceneActorOwnershipV1.independentLayers;

  bool get isValid {
    bool point(Offset p) =>
        p.dx.isFinite &&
        p.dy.isFinite &&
        p.dx >= 0 &&
        p.dx <= 1 &&
        p.dy >= 0 &&
        p.dy <= 1;
    bool rect(Rect r) => !r.isEmpty && point(r.topLeft) && point(r.bottomRight);
    return id.isNotEmpty &&
        assetPath.isNotEmpty &&
        sourceSize.width.isFinite &&
        sourceSize.height.isFinite &&
        sourceSize.width > 0 &&
        sourceSize.height > 0 &&
        tableBoundary.length >= 3 &&
        tableBoundary.every(point) &&
        rect(feltSafeRegion) &&
        seatAnchorsFromHero.length == 6 &&
        betAnchorsFromHero.length == 6 &&
        holeCardAnchorsFromHero.length == 6 &&
        dealerAnchorsFromHero.length == 6 &&
        [
          ...seatAnchorsFromHero,
          ...betAnchorsFromHero,
          ...holeCardAnchorsFromHero,
          ...dealerAnchorsFromHero,
          heroAnchor,
          boardAnchor,
          potAnchor,
          streetAnchor,
          clueAnchor,
        ].every(point) &&
        holeCardAnchorsFromHero.first == heroAnchor &&
        [
          heroCardWidth,
          opponentCardWidth,
          boardCardWidth,
        ].every((v) => v.isFinite && v > 0 && v < .2) &&
        heroCardTilt.isFinite &&
        heroCardTilt.abs() <= .2 &&
        (fit == BoxFit.contain || fit == BoxFit.cover) &&
        alignment.x.isFinite &&
        alignment.y.isFinite &&
        alignment.x.abs() <= 3 &&
        alignment.y.abs() <= 3 &&
        uiExclusionZones.every(rect) &&
        [
          controlShelfTop,
          headerScrimBottom,
        ].every((v) => v == null || (v.isFinite && v > 0 && v < 1));
  }

  /// A baked seated person can remain at the table after folding: the existing
  /// Folded badge and card visibility carry that state. An empty seat cannot be
  /// represented by this art. No missing actor/mask/state image is invented.
  bool supports(Act0TableStateV1 table) =>
      isValid &&
      table.tableFormat == Act0TableFormatV1.sixMax &&
      table.playerCount == 6 &&
      table.seats.length == 6 &&
      table.seats.map((s) => s.seatId).toSet().length == 6 &&
      table.seats
          .map((s) => s.seatLabel.toUpperCase())
          .toSet()
          .containsAll(table.canonicalSeatOrder) &&
      table.seats.where((s) => s.isHero).length == 1 &&
      (table.heroSeatId == null || table.heroSeatId == table.heroSeat.seatId) &&
      table.heroCards.length <= 2 &&
      const [0, 3, 4, 5].contains(table.boardCards.length) &&
      table.seats.every(
        (s) =>
            (supportsEmptySeats || s.isOccupied) &&
            (supportsFoldedSeatedPlayers || (!s.isFolded && s.isInHand)) &&
            s.holeCards.length <= 2,
      );

  /// Select once for the complete source scenario, including teaching variants.
  /// Feedback/highlight changes cannot select a different room mid-attempt.
  bool supportsScenario(Iterable<Act0TableStateV1> tables) =>
      tables.isNotEmpty && tables.every(supports);

  Act0SceneRegistrationV1 register(Size viewport) =>
      Act0SceneRegistrationV1(this, viewport);

  Map<String, Object> get calibrationData {
    List<double> point(Offset p) => [p.dx, p.dy];
    return {
      'id': id,
      'labels': seatAnchorsFromHero.map(point).toList(),
      'holeCards': holeCardAnchorsFromHero.map(point).toList(),
      'bets': betAnchorsFromHero.map(point).toList(),
      'dealer': dealerAnchorsFromHero.map(point).toList(),
      'board': point(boardAnchor),
      'pot': point(potAnchor),
      'street': point(streetAnchor),
      'clue': point(clueAnchor),
      'heroCardWidth': heroCardWidth,
      'opponentCardWidth': opponentCardWidth,
      'boardCardWidth': boardCardWidth,
      'heroCardTilt': heroCardTilt,
      'alignment': [alignment.x, alignment.y],
    };
  }
}

/// Single affine image-to-scene transform used by both paint and every overlay.
@immutable
class Act0SceneRegistrationV1 {
  Act0SceneRegistrationV1(this.profile, this.viewport) {
    if (profile.framing == Act0SceneFramingV1.masterTable) {
      // Fit the art to a safe runner viewport, independent of question height,
      // board count, feedback or which controls are currently visible.
      final widthBudget = (viewport.width - 16).clamp(1.0, 480.0);
      final heightBudget = (viewport.height * .49).clamp(1.0, 480.0);
      final artWidth = widthBudget < heightBudget ? widthBudget : heightBudget;
      final scale = artWidth / profile.sourceSize.width;
      final hero = profile.seatAnchorsFromHero.first;
      sourceRect = Offset.zero & profile.sourceSize;
      destinationRect = Rect.fromLTWH(
        viewport.width / 2 - hero.dx * artWidth,
        viewport.height * .59 - hero.dy * profile.sourceSize.height * scale,
        artWidth,
        profile.sourceSize.height * scale,
      );
      return;
    }
    final fitted = applyBoxFit(profile.fit, profile.sourceSize, viewport);
    sourceRect = profile.alignment.inscribe(
      fitted.source,
      Offset.zero & profile.sourceSize,
    );
    destinationRect = profile.alignment.inscribe(
      fitted.destination,
      Offset.zero & viewport,
    );
  }
  final Act0SceneProfileV1 profile;
  final Size viewport;
  late final Rect sourceRect, destinationRect;
  Offset map(Offset imagePoint) => Offset(
    destinationRect.left +
        (imagePoint.dx * profile.sourceSize.width - sourceRect.left) *
            destinationRect.width /
            sourceRect.width,
    destinationRect.top +
        (imagePoint.dy * profile.sourceSize.height - sourceRect.top) *
            destinationRect.height /
            sourceRect.height,
  );
  Offset unmap(Offset scenePoint) => Offset(
    (sourceRect.left +
            (scenePoint.dx - destinationRect.left) *
                sourceRect.width /
                destinationRect.width) /
        profile.sourceSize.width,
    (sourceRect.top +
            (scenePoint.dy - destinationRect.top) *
                sourceRect.height /
                destinationRect.height) /
        profile.sourceSize.height,
  );
  Rect mapRect(Rect region) =>
      Rect.fromPoints(map(region.topLeft), map(region.bottomRight));
}

/// The existing owner-selected clean plate. Coordinates are provisional for
/// owner-visible F7 calibration, not an accepted/frozen production composition.
/// No state-specific art is available.
/// In particular, there are no empty-chair, removed-player or animated poses.
const act0PremiumTableSceneProfileV1 = Act0SceneProfileV1(
  id: 'owner_clean_six_seated_p1_runtime_v1',
  assetPath:
      'assets/design/sharky/pw_c3/owner_clean_table_candidate_965x1629.png',
  sourceSize: Size(965, 1629),
  // P1 runtime registration, derived from C1 and measured against the actual
  // felt/rail/face/hand regions of this plate at 393x852. The uniform contain
  // mapping lifts the plate slightly so the baked Hero hands stay above the
  // control shelf. Pending owner promotion; not a frozen composition.
  alignment: Alignment(0, -1.57),
  tableBoundary: [
    Offset(.37, .35),
    Offset(.69, .35),
    Offset(.83, .60),
    Offset(.90, .79),
    Offset(.74, .90),
    Offset(.27, .90),
    Offset(.12, .78),
    Offset(.24, .57),
  ],
  feltSafeRegion: Rect.fromLTRB(.38, .40, .69, .72),
  heroAnchor: Offset(0.48, 0.705),
  // Nameplates rest on the rail in front of each player, clear of faces and
  // of the hands/arms that touch the rail.
  seatAnchorsFromHero: [
    Offset(0.48, 0.778),
    Offset(0.2, 0.695),
    Offset(0.285, 0.478),
    Offset(0.52, 0.362),
    Offset(0.75, 0.472),
    Offset(0.86, 0.67),
  ],
  holeCardAnchorsFromHero: [
    Offset(0.48, 0.705),
    Offset(0.31, 0.63),
    Offset(0.405, 0.44),
    Offset(0.52, 0.4),
    Offset(0.635, 0.44),
    Offset(0.69, 0.63),
  ],
  dealerAnchorsFromHero: [
    Offset(0.635, 0.775),
    Offset(0.27, 0.735),
    Offset(0.4, 0.39),
    Offset(0.61, 0.355),
    Offset(0.64, 0.39),
    Offset(0.79, 0.715),
  ],
  heroCardWidth: .10,
  opponentCardWidth: 0.045,
  boardCardWidth: 0.066,
  heroCardTilt: .035,
  // Commitments sit on measured felt, between each player's cards and the
  // board, never on the rail.
  betAnchorsFromHero: [
    // The two nearest commitments clear the hero's cards and nameplate.
    Offset(0.69, 0.755),
    Offset(0.28, 0.755),
    // Side commitments finish above the board's first and last slots.
    Offset(0.358, 0.507),
    Offset(0.52, 0.458),
    Offset(0.682, 0.507),
    Offset(0.715, 0.685),
  ],
  boardAnchor: Offset(0.52, 0.574),
  potAnchor: Offset(0.52, 0.632),
  streetAnchor: Offset(0.52, 0.528),
  clueAnchor: Offset(0.52, 0.492),
  uiExclusionZones: [Rect.fromLTRB(0, 0, 1, .18), Rect.fromLTRB(0, .875, 1, 1)],
  actorOwnership: Act0SceneActorOwnershipV1.bakedIntoPlate,
  supportsFoldedSeatedPlayers: true,
  supportsEmptySeats: false,
  controlShelfTop: .875,
  headerScrimBottom: .245,
);

/// Frozen Academy Midnight Teal / Brass palette constants owned by Modern Table
/// scenes (R58 plate edge fade, opponent labels, and Academy procedural
/// fallback). Kept outside Act0SkinTokensV1 so UI skin-swap rehearsal leaves
/// Modern Table pixels untouched.
const Color act0MasterTableBackdropV1 =
    Act0ClubNightTokensV1.masterTableBackdrop;
const Color act0MasterTableBackdropTransparentV1 =
    Act0ClubNightTokensV1.masterTableBackdropTransparent;
const Color act0MasterTableFoldedDimCoreV1 =
    Act0ClubNightTokensV1.masterTableFoldedDimCore;
const Color act0MasterTableFoldedDimMidV1 =
    Act0ClubNightTokensV1.masterTableFoldedDimMid;
const Color act0MasterTableSurfaceHighlightV1 =
    Act0ClubNightTokensV1.masterTableSurfaceHighlight;
const Color act0MasterTableBrassV1 = Act0ClubNightTokensV1.masterTableBrass;
const Color act0MasterTableAccentSoftV1 =
    Act0ClubNightTokensV1.masterTableAccentSoft;
const Color act0MasterTableOnSurfaceV1 =
    Act0ClubNightTokensV1.masterTableOnSurface;
const Color act0MasterTableMutedV1 = Act0ClubNightTokensV1.masterTableMuted;

/// R58 is the R34-registered portrait plate. UI points come from the measured
/// R55/R58 overlay, in source pixels, in clockwise physical order from Hero.
const act0R58MasterTableProfileV1 = Act0SceneProfileV1(
  id: 'r58_6max_r34',
  assetPath: 'assets/design/sharky/master_table/r58_6max.png',
  sourceSize: Size(965, 1630),
  framing: Act0SceneFramingV1.masterTable,
  tableBoundary: [
    Offset(510 / 965, 575 / 1630),
    Offset(761 / 965, 693 / 1630),
    Offset(812.5 / 965, 1065 / 1630),
    Offset(510 / 965, 1313 / 1630),
    Offset(207.5 / 965, 1065 / 1630),
    Offset(259 / 965, 693 / 1630),
  ],
  feltSafeRegion: Rect.fromLTRB(327 / 965, 755 / 1630, 694 / 965, 1188 / 1630),
  heroAnchor: Offset(510 / 965, 1154 / 1630),
  seatAnchorsFromHero: [
    Offset(510 / 965, 1264 / 1630),
    Offset(108 / 965, 1019 / 1630),
    Offset(205 / 965, 614 / 1630),
    Offset(510 / 965, 538 / 1630),
    Offset(812 / 965, 614 / 1630),
    Offset(855 / 965, 1019 / 1630),
  ],
  holeCardAnchorsFromHero: [
    Offset(510 / 965, 1154 / 1630),
    Offset(108 / 965, 1105 / 1630),
    Offset(205 / 965, 700 / 1630),
    Offset(510 / 965, 624 / 1630),
    Offset(812 / 965, 700 / 1630),
    Offset(855 / 965, 1105 / 1630),
  ],
  betAnchorsFromHero: [
    Offset(728 / 965, 1168 / 1630),
    Offset(186 / 965, 1196 / 1630),
    Offset(202 / 965, 792 / 1630),
    Offset(702 / 965, 646 / 1630),
    Offset(818 / 965, 792 / 1630),
    Offset(856 / 965, 1246 / 1630),
  ],
  dealerAnchorsFromHero: [
    Offset(665 / 965, 1264 / 1630),
    Offset(210 / 965, 1019 / 1630),
    Offset(315 / 965, 614 / 1630),
    Offset(617 / 965, 538 / 1630),
    Offset(700 / 965, 614 / 1630),
    Offset(753 / 965, 1019 / 1630),
  ],
  heroCardWidth: 98 / 965,
  opponentCardWidth: 38 / 965,
  boardCardWidth: 77 / 965,
  boardAnchor: Offset(510 / 965, 916 / 1630),
  potAnchor: Offset(510 / 965, 790 / 1630),
  streetAnchor: Offset(510 / 965, 706 / 1630),
  clueAnchor: Offset(510 / 965, 1027 / 1630),
  uiExclusionZones: [Rect.fromLTRB(0, 0, 1, .245), Rect.fromLTRB(0, .86, 1, 1)],
  actorOwnership: Act0SceneActorOwnershipV1.bakedIntoPlate,
  supportsFoldedSeatedPlayers: true,
  supportsEmptySeats: false,
  headerScrimBottom: .32,
  controlShelfTop: .855,
);

/// Small blind-post markers sit by the upper owner's hand, clear of the
/// lower portrait, owner card backs, and the center street/pot lane.
/// Larger action markers retain the live betting lane.
const act0R58UpperBlindPostAnchorsV1 = {
  2: Offset(342 / 965, 626 / 1630),
  4: Offset(678 / 965, 626 / 1630),
};

/// Far-seat (slot 3) posted blinds sit on the open flank beside seat 3's cards:
/// SB sits left (when BB is at slot 4); BB sits right (when SB is at slot 2).
const act0R58FarSmallBlindPostAnchorV1 = Offset(336 / 965, 626 / 1630);
const act0R58FarBigBlindPostAnchorV1 = Offset(684 / 965, 626 / 1630);

/// Far-seat (slot 3) commitment when opponents' cards are face-up heads-up:
/// sits upper-right beside seat 3 (strictly nearer seat 3 than seat 4) and
/// clears both the revealed cards and the center street lane.
const act0R58FarRevealedBetAnchorV1 = Offset(384 / 965, 576 / 1630);

/// Portrait regions in the R58 plate, excluding the live data overlays.
const act0R58PortraitRegionsV1 = [
  Rect.zero,
  Rect.fromLTWH(-43, 640, 305, 451),
  Rect.fromLTWH(106, 410, 271, 371),
  Rect.fromLTWH(400, 337, 230, 266),
  Rect.fromLTWH(652, 422, 270, 380),
  Rect.fromLTWH(708, 707, 288, 397),
];

/// Review calibration is supplied as data, not permanent A/B/C production
/// presets. Bad/missing fields fail closed at the asset/compatibility gate.
Act0SceneProfileV1? act0SceneProfileFromCalibrationV1(String data) {
  if (data.isEmpty) return act0PremiumTableSceneProfileV1;
  try {
    final j = jsonDecode(data) as Map<String, dynamic>;
    Offset point(dynamic v) =>
        Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
    List<Offset> points(String key) =>
        (j[key] as List).map(point).toList(growable: false);
    final p = act0PremiumTableSceneProfileV1;
    final cards = points('holeCards');
    final result = Act0SceneProfileV1(
      id: '${p.id}_${j['id']}',
      assetPath: p.assetPath,
      sourceSize: p.sourceSize,
      alignment: j['alignment'] == null
          ? p.alignment
          : Alignment(
              (j['alignment'][0] as num).toDouble(),
              (j['alignment'][1] as num).toDouble(),
            ),
      tableBoundary: p.tableBoundary,
      feltSafeRegion: p.feltSafeRegion,
      seatAnchorsFromHero: points('labels'),
      betAnchorsFromHero: points('bets'),
      holeCardAnchorsFromHero: cards,
      dealerAnchorsFromHero: points('dealer'),
      heroAnchor: cards.first,
      boardAnchor: point(j['board']),
      potAnchor: point(j['pot']),
      streetAnchor: point(j['street']),
      clueAnchor: point(j['clue']),
      heroCardWidth: (j['heroCardWidth'] as num).toDouble(),
      opponentCardWidth: (j['opponentCardWidth'] as num).toDouble(),
      boardCardWidth: (j['boardCardWidth'] as num).toDouble(),
      heroCardTilt: (j['heroCardTilt'] as num).toDouble(),
      uiExclusionZones: p.uiExclusionZones,
      controlShelfTop: p.controlShelfTop,
      headerScrimBottom: p.headerScrimBottom,
      actorOwnership: p.actorOwnership,
      supportsFoldedSeatedPlayers: p.supportsFoldedSeatedPlayers,
      supportsEmptySeats: p.supportsEmptySeats,
    );
    return result.isValid ? result : null;
  } catch (_) {
    return null;
  }
}
