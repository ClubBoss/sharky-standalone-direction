import 'package:flutter/material.dart';

import 'act0_shell_state_v1.dart' show Act0WorldStateV1;
import 'package:poker_analyzer/ui_v2/act0_shell/skin/act0_skin_tokens_v1.dart';

typedef _T = Act0SkinTokensV1;

/// Visual state for a world medallion inside Worlds and Learn Academy surfaces.
enum Act0WorldEmblemStateV1 {
  completed,
  passedByRulesCheck,
  active,
  nextUp,
  locked,
}

Act0WorldEmblemStateV1 act0WorldEmblemStateForStatusV1(
  Act0WorldStateV1 status,
) => switch (status) {
  Act0WorldStateV1.completed => Act0WorldEmblemStateV1.completed,
  Act0WorldStateV1.passedByRulesCheck =>
    Act0WorldEmblemStateV1.passedByRulesCheck,
  Act0WorldStateV1.current => Act0WorldEmblemStateV1.active,
  Act0WorldStateV1.locked => Act0WorldEmblemStateV1.locked,
};

/// Returns the bespoke W1–W12 world medallion asset path, or `null` for W13+
/// so future pilot worlds fall back cleanly to numbered Academy medallions.
String? act0WorldEmblemAssetForWorldV1(int worldNumber) {
  if (worldNumber < 1 || worldNumber > 12) return null;
  final padded = worldNumber.toString().padLeft(2, '0');
  return 'assets/design/sharky/worlds/world_$padded.png';
}

/// Renders Sharky's brushed-brass & ocean-teal world medallion (W1–W12) with
/// distinct state framing and a safe numbered fallback for W13+.
///
/// Set [showCornerSeal] to `false` (default) when the host card already renders
/// a non-color-only state badge (e.g. `_StateBadgeV1` in `_WorldNodeV1`) to
/// avoid duplicating status badges.
class Act0WorldEmblemV1 extends StatelessWidget {
  const Act0WorldEmblemV1({
    super.key,
    required this.worldNumber,
    required this.state,
    this.size = 46,
    this.showCornerSeal = false,
    this.imageOverride,
  });

  final int worldNumber;
  final Act0WorldEmblemStateV1 state;
  final double size;
  final bool showCornerSeal;
  final ImageProvider? imageOverride;

  // Cool slate desaturation matrix for locked medallions so future worlds keep
  // their unique crest silhouette while clearly receding behind active worlds.
  static const ColorFilter _lockedColorFilter = ColorFilter.matrix(<double>[
    0.26, 0.44, 0.12, 0, 0, //
    0.22, 0.48, 0.16, 0, 6, //
    0.20, 0.44, 0.24, 0, 12, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final assetPath = act0WorldEmblemAssetForWorldV1(worldNumber);
    final isLocked = state == Act0WorldEmblemStateV1.locked;
    final isActive = state == Act0WorldEmblemStateV1.active;
    final isCompleted = state == Act0WorldEmblemStateV1.completed;
    final isSkipped = state == Act0WorldEmblemStateV1.passedByRulesCheck;
    final isNext = state == Act0WorldEmblemStateV1.nextUp;

    final haloColor = isActive
        ? _T.accent
        : isCompleted
        ? _T.ok.withValues(alpha: _T.edgeSoft)
        : isSkipped
        ? _T.ok.withValues(alpha: _T.tintStrong)
        : isNext
        ? _T.academyAccentSoft.withValues(alpha: _T.edgeSoft)
        : _T.academyLine;

    final double ringWidth = isActive
        ? 1.6
        : isCompleted
        ? 1.4
        : isNext
        ? 1.2
        : 1.0;

    final Widget fallbackNumber = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActive ? _T.academyTealDeep : _T.academyRaised,
        border: Border.all(color: haloColor, width: ringWidth),
      ),
      child: Text(
        '$worldNumber',
        style: _T.tag.copyWith(
          color: isLocked ? _T.academyMuted : _T.academyOnSurface,
        ),
      ),
    );

    Widget emblemCore;
    if (imageOverride == null && assetPath == null) {
      emblemCore = fallbackNumber;
    } else {
      final img = imageOverride != null
          ? Image(
              image: imageOverride!,
              width: size,
              height: size,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => fallbackNumber,
            )
          : Image.asset(
              assetPath!,
              width: size,
              height: size,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => fallbackNumber,
            );
      final treated = isLocked
          ? Opacity(
              opacity: 0.56,
              child: ColorFiltered(colorFilter: _lockedColorFilter, child: img),
            )
          : isSkipped
          ? Opacity(opacity: 0.86, child: img)
          : isNext
          ? Opacity(opacity: 0.92, child: img)
          : img;
      emblemCore = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: haloColor, width: ringWidth),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: _T.accent.withValues(alpha: _T.edgeSoft),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: ClipOval(child: treated),
      );
    }

    if (!showCornerSeal) return emblemCore;

    // Non-color-only corner seal for standalone placements without a text badge.
    final (IconData? sealIcon, Color sealBg, Color sealFg) = isCompleted
        ? (Icons.check_rounded, _T.ok, _T.onAccent)
        : isSkipped
        ? (Icons.fast_forward_rounded, _T.ok, _T.onAccent)
        : isLocked
        ? (Icons.lock_outline_rounded, _T.academyRaised, _T.academyMuted)
        : (null, _T.transparent, _T.transparent);

    if (sealIcon == null) return emblemCore;

    final sealSize = (size * 0.36).clamp(14.0, 20.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          emblemCore,
          Positioned(
            right: -2,
            bottom: -2,
            child: ExcludeSemantics(
              child: Container(
                width: sealSize,
                height: sealSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sealBg,
                  border: Border.all(color: _T.academyBackground, width: 1.5),
                ),
                child: Icon(sealIcon, size: sealSize * 0.64, color: sealFg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
