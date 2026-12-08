import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_mana.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:material_ui/material_ui.dart';

/// A card's colour identity as a row of mana pips, each with its letter.
///
/// Screen readers hear the colour names instead of the letters.
class ColourPips extends StatelessWidget {
  /// Creates pips for [colorIdentity]: WUBRG letters, empty for colourless.
  const ColourPips({required this.colorIdentity, super.key});

  /// The colour identity.
  final String colorIdentity;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final letters = colorIdentity.isEmpty
        ? const ['C']
        : colorIdentity.split('');
    final label = colorIdentity.isEmpty
        ? l.colourColourless
        : [for (final letter in letters) colourName(l, letter)].join(', ');
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: LabShapes.of(context).tightGap / 2,
          children: [for (final letter in letters) _Pip(letter: letter)],
        ),
      ),
    );
  }
}

/// The name of the colour [letter] stands for.
String colourName(AppLocalizations l, String letter) => switch (letter) {
  'W' => l.colourWhite,
  'U' => l.colourBlue,
  'B' => l.colourBlack,
  'R' => l.colourRed,
  'G' => l.colourGreen,
  _ => l.colourColourless,
};

class _Pip extends StatelessWidget {
  const _Pip({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final mana = LabMana.of(context);
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    // Grows with the reader's text size so the letter always fits.
    final size = MediaQuery.textScalerOf(context).scale(shapes.gutter * 1.25);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: mana.fill(letter),
        shape: BoxShape.circle,
        border: Border.all(color: colors.consoleEdge, width: shapes.rimWidth),
      ),
      child: Text(
        letter,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: mana.inkOn(letter),
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
