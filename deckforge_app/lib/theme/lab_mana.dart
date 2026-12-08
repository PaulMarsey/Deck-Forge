import 'package:deckforge/theme/primitives.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of Magic's five mana colours and colourless, for the pips
/// that show a card's colour identity.
///
/// Each pip also carries its letter (W, U, B, R, G or C), so colour is never
/// the only way to tell them apart; [inkOn] gives a letter colour that
/// reads on each pip.
@immutable
class LabMana extends ThemeExtension<LabMana> {
  /// Creates the mana colours.
  const LabMana({
    required this.white,
    required this.blue,
    required this.black,
    required this.red,
    required this.green,
    required this.colourless,
    required this.darkInk,
    required this.lightInk,
  });

  /// The standard mana colours.
  static const LabMana standard = LabMana(
    white: Primitives.cream94,
    blue: Primitives.sky67,
    black: Primitives.plum34,
    red: Primitives.coral69,
    green: Primitives.leaf68,
    colourless: Primitives.stone78,
    darkInk: Primitives.steel20,
    lightInk: Primitives.frost94,
  );

  /// White mana.
  final Color white;

  /// Blue mana.
  final Color blue;

  /// Black mana.
  final Color black;

  /// Red mana.
  final Color red;

  /// Green mana.
  final Color green;

  /// Colourless.
  final Color colourless;

  /// The letter colour on pale pips.
  final Color darkInk;

  /// The letter colour on the black pip.
  final Color lightInk;

  /// The pip colour for a colour letter: W, U, B, R or G, anything else
  /// being colourless.
  Color fill(String letter) => switch (letter) {
    'W' => white,
    'U' => blue,
    'B' => black,
    'R' => red,
    'G' => green,
    _ => colourless,
  };

  /// The letter colour that reads on [letter]'s pip.
  Color inkOn(String letter) => letter == 'B' ? lightInk : darkInk;

  /// The mana colours for [context]. Asserts if the theme was built
  /// without them.
  static LabMana of(BuildContext context) {
    final mana = Theme.of(context).extension<LabMana>();
    assert(mana != null, 'LabMana missing: use LabThemes.');
    return mana!;
  }

  @override
  LabMana copyWith({
    Color? white,
    Color? blue,
    Color? black,
    Color? red,
    Color? green,
    Color? colourless,
    Color? darkInk,
    Color? lightInk,
  }) {
    return LabMana(
      white: white ?? this.white,
      blue: blue ?? this.blue,
      black: black ?? this.black,
      red: red ?? this.red,
      green: green ?? this.green,
      colourless: colourless ?? this.colourless,
      darkInk: darkInk ?? this.darkInk,
      lightInk: lightInk ?? this.lightInk,
    );
  }

  @override
  LabMana lerp(ThemeExtension<LabMana>? other, double t) {
    if (other is! LabMana) return this;
    return LabMana(
      white: Color.lerp(white, other.white, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
      black: Color.lerp(black, other.black, t)!,
      red: Color.lerp(red, other.red, t)!,
      green: Color.lerp(green, other.green, t)!,
      colourless: Color.lerp(colourless, other.colourless, t)!,
      darkInk: Color.lerp(darkInk, other.darkInk, t)!,
      lightInk: Color.lerp(lightInk, other.lightInk, t)!,
    );
  }
}
