import 'package:deckforge/theme/lab_colors.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

/// Everything the opening painter needs: the theme's colours, snapshotted
/// at the widget layer, and a seed for its scratches and sparks.
@immutable
class IntroScene {
  /// Creates a scene.
  const IntroScene({
    required this.floor,
    required this.slab,
    required this.slabShade,
    required this.onSlabMuted,
    required this.steel,
    required this.rim,
    required this.cardFace,
    required this.strap,
    required this.cable,
    required this.glow,
    required this.glowCore,
    required this.shadow,
    this.seed = 7,
  });

  /// A scene from the theme's colour slots.
  factory IntroScene.from(LabColors colors) => IntroScene(
    floor: colors.floor,
    slab: colors.slab,
    slabShade: colors.slabShade,
    onSlabMuted: colors.onSlabMuted,
    steel: colors.console,
    rim: colors.consoleEdge,
    cardFace: colors.onSlab,
    strap: colors.strap,
    cable: colors.cable,
    glow: colors.glow,
    glowCore: colors.glowCore,
    shadow: colors.shadow,
  );

  /// The floor.
  final Color floor;

  /// The slab.
  final Color slab;

  /// The slab in shadow.
  final Color slabShade;

  /// Scratches on the slab.
  final Color onSlabMuted;

  /// The arm and buckles.
  final Color steel;

  /// Machined edges.
  final Color rim;

  /// The card's face.
  final Color cardFace;

  /// Straps and dark cables.
  final Color strap;

  /// Blue cable tubes.
  final Color cable;

  /// Emitted light.
  final Color glow;

  /// The hottest light.
  final Color glowCore;

  /// Shadows cast on the slab.
  final Color shadow;

  /// Seed for the scratches and sparks.
  final int seed;

  @override
  bool operator ==(Object other) =>
      other is IntroScene &&
      other.floor == floor &&
      other.slab == slab &&
      other.slabShade == slabShade &&
      other.onSlabMuted == onSlabMuted &&
      other.steel == steel &&
      other.rim == rim &&
      other.cardFace == cardFace &&
      other.strap == strap &&
      other.cable == cable &&
      other.glow == glow &&
      other.glowCore == glowCore &&
      other.shadow == shadow &&
      other.seed == seed;

  @override
  int get hashCode => Object.hash(
    floor,
    slab,
    slabShade,
    onSlabMuted,
    steel,
    rim,
    cardFace,
    strap,
    cable,
    glow,
    glowCore,
    shadow,
    seed,
  );
}
