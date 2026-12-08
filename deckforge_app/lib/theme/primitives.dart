import 'dart:ui';

/// Tier-1 colour primitives for the night-lab look.
///
/// Each name is the hue family plus its measured OKLCH lightness ×100, so a
/// new step slots in by value. This is the only file in the app allowed a
/// raw colour literal; widgets read the semantic slots in `LabColors`.
abstract final class Primitives {
  /// Night steel: the floor behind every surface.
  static const Color steel20 = Color(0xFF0E171D);

  /// Deep steel: shadowed machinery and ink on the slab.
  static const Color steel25 = Color(0xFF18232A);

  /// Steel: consoles, buttons and the nav bar.
  static const Color steel33 = Color(0xFF2C363D);

  /// Muted ink on the slab.
  static const Color steel46 = Color(0xFF4E5A62);

  /// Machined edges and rims.
  static const Color steel49 = Color(0xFF56636B);

  /// Muted text on the floor.
  static const Color steel70 = Color(0xFF93A0A8);

  /// Frost: main text on the floor.
  static const Color frost94 = Color(0xFFE6ECEE);

  /// Slab shade: the lab table in shadow.
  static const Color bone83 = Color(0xFFC7C9C4);

  /// Slab: the lab table under light.
  static const Color bone89 = Color(0xFFDCDAD2);

  /// Slab highlight: input wells and raised spots on the slab.
  static const Color bone94 = Color(0xFFECEAE3);

  /// Nylon strap black.
  static const Color strap22 = Color(0xFF22272A);

  /// Charge cyan: emitted light only.
  static const Color cyan82 = Color(0xFF47D7FF);

  /// Charge cyan at its hottest.
  static const Color cyan94 = Color(0xFFC8F4FF);

  /// Deep cyan: links and accents printed on the slab.
  static const Color cyan46 = Color(0xFF065F8A);

  /// Cable blue: the tubes running into the slab.
  static const Color blue59 = Color(0xFF1E7FE0);

  /// Amber status lamp.
  static const Color amber81 = Color(0xFFFFB03B);

  /// Amber printed on the slab.
  static const Color amber49 = Color(0xFF8A5000);

  /// Red status lamp.
  static const Color red69 = Color(0xFFFF5A4A);

  /// Red printed on the slab.
  static const Color red48 = Color(0xFFA8231B);

  /// Green status lamp.
  static const Color green77 = Color(0xFF5BD08A);

  /// Green printed on the slab.
  static const Color green47 = Color(0xFF1F6B3A);

  /// Pure black at a third, for drop shadows under slabs.
  static const Color shadow = Color(0x55000000);
}
