import 'package:deckforge/theme/primitives.dart';
import 'package:material_ui/material_ui.dart';

/// Tier-2 colour slots, named by role.
///
/// The app has one look: a night lab floor with pale slabs lying on it. Text
/// and controls on the floor use the `onFloor…` slots; anything inside a
/// slab uses the `onSlab…` slots.
@immutable
class LabColors extends ThemeExtension<LabColors> {
  /// Creates a full set of colour slots.
  const LabColors({
    required this.floor,
    required this.console,
    required this.consoleEdge,
    required this.onFloor,
    required this.onFloorMuted,
    required this.slab,
    required this.slabShade,
    required this.slabWell,
    required this.onSlab,
    required this.onSlabMuted,
    required this.slabHairline,
    required this.strap,
    required this.glow,
    required this.glowCore,
    required this.glowOnSlab,
    required this.cable,
    required this.warning,
    required this.danger,
    required this.success,
    required this.warningOnSlab,
    required this.dangerOnSlab,
    required this.successOnSlab,
    required this.shadow,
  });

  /// The night-lab palette.
  static const LabColors night = LabColors(
    floor: Primitives.steel20,
    console: Primitives.steel33,
    consoleEdge: Primitives.steel49,
    onFloor: Primitives.frost94,
    onFloorMuted: Primitives.steel70,
    slab: Primitives.bone89,
    slabShade: Primitives.bone83,
    slabWell: Primitives.bone94,
    onSlab: Primitives.steel25,
    onSlabMuted: Primitives.steel46,
    slabHairline: Primitives.bone83,
    strap: Primitives.strap22,
    glow: Primitives.cyan82,
    glowCore: Primitives.cyan94,
    glowOnSlab: Primitives.cyan46,
    cable: Primitives.blue59,
    warning: Primitives.amber81,
    danger: Primitives.red69,
    success: Primitives.green77,
    warningOnSlab: Primitives.amber49,
    dangerOnSlab: Primitives.red48,
    successOnSlab: Primitives.green47,
    shadow: Primitives.shadow,
  );

  /// The floor behind everything.
  final Color floor;

  /// Steel consoles: the nav bar, header and buttons.
  final Color console;

  /// Machined rims around consoles and slabs.
  final Color consoleEdge;

  /// Main text on the floor and on consoles.
  final Color onFloor;

  /// Secondary text on the floor and on consoles.
  final Color onFloorMuted;

  /// A slab: the pale lab-table surface that content sits on.
  final Color slab;

  /// The slab in shadow. Surfaces only, never behind muted text.
  final Color slabShade;

  /// Input wells and raised spots on a slab.
  final Color slabWell;

  /// Main text on a slab.
  final Color onSlab;

  /// Secondary text on a slab.
  final Color onSlabMuted;

  /// Dividers on a slab.
  final Color slabHairline;

  /// Straps that hold things to the slab.
  final Color strap;

  /// Emitted cyan light: edges, lamps, focus.
  final Color glow;

  /// The hottest point of the glow.
  final Color glowCore;

  /// Cyan printed on a slab: links and selected states.
  final Color glowOnSlab;

  /// Blue cable tubes.
  final Color cable;

  /// Amber lamp on the floor.
  final Color warning;

  /// Red lamp on the floor.
  final Color danger;

  /// Green lamp on the floor.
  final Color success;

  /// Amber printed on a slab.
  final Color warningOnSlab;

  /// Red printed on a slab.
  final Color dangerOnSlab;

  /// Green printed on a slab.
  final Color successOnSlab;

  /// Drop shadow under slabs and consoles.
  final Color shadow;

  /// The slots for [context]. Asserts if the theme was built without them.
  static LabColors of(BuildContext context) {
    final colors = Theme.of(context).extension<LabColors>();
    assert(colors != null, 'LabColors missing: use LabThemes.');
    return colors!;
  }

  @override
  LabColors copyWith({
    Color? floor,
    Color? console,
    Color? consoleEdge,
    Color? onFloor,
    Color? onFloorMuted,
    Color? slab,
    Color? slabShade,
    Color? slabWell,
    Color? onSlab,
    Color? onSlabMuted,
    Color? slabHairline,
    Color? strap,
    Color? glow,
    Color? glowCore,
    Color? glowOnSlab,
    Color? cable,
    Color? warning,
    Color? danger,
    Color? success,
    Color? warningOnSlab,
    Color? dangerOnSlab,
    Color? successOnSlab,
    Color? shadow,
  }) {
    return LabColors(
      floor: floor ?? this.floor,
      console: console ?? this.console,
      consoleEdge: consoleEdge ?? this.consoleEdge,
      onFloor: onFloor ?? this.onFloor,
      onFloorMuted: onFloorMuted ?? this.onFloorMuted,
      slab: slab ?? this.slab,
      slabShade: slabShade ?? this.slabShade,
      slabWell: slabWell ?? this.slabWell,
      onSlab: onSlab ?? this.onSlab,
      onSlabMuted: onSlabMuted ?? this.onSlabMuted,
      slabHairline: slabHairline ?? this.slabHairline,
      strap: strap ?? this.strap,
      glow: glow ?? this.glow,
      glowCore: glowCore ?? this.glowCore,
      glowOnSlab: glowOnSlab ?? this.glowOnSlab,
      cable: cable ?? this.cable,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      success: success ?? this.success,
      warningOnSlab: warningOnSlab ?? this.warningOnSlab,
      dangerOnSlab: dangerOnSlab ?? this.dangerOnSlab,
      successOnSlab: successOnSlab ?? this.successOnSlab,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  LabColors lerp(ThemeExtension<LabColors>? other, double t) {
    if (other is! LabColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return LabColors(
      floor: mix(floor, other.floor),
      console: mix(console, other.console),
      consoleEdge: mix(consoleEdge, other.consoleEdge),
      onFloor: mix(onFloor, other.onFloor),
      onFloorMuted: mix(onFloorMuted, other.onFloorMuted),
      slab: mix(slab, other.slab),
      slabShade: mix(slabShade, other.slabShade),
      slabWell: mix(slabWell, other.slabWell),
      onSlab: mix(onSlab, other.onSlab),
      onSlabMuted: mix(onSlabMuted, other.onSlabMuted),
      slabHairline: mix(slabHairline, other.slabHairline),
      strap: mix(strap, other.strap),
      glow: mix(glow, other.glow),
      glowCore: mix(glowCore, other.glowCore),
      glowOnSlab: mix(glowOnSlab, other.glowOnSlab),
      cable: mix(cable, other.cable),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      success: mix(success, other.success),
      warningOnSlab: mix(warningOnSlab, other.warningOnSlab),
      dangerOnSlab: mix(dangerOnSlab, other.dangerOnSlab),
      successOnSlab: mix(successOnSlab, other.successOnSlab),
      shadow: mix(shadow, other.shadow),
    );
  }
}
