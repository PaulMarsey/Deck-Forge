import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/colour_pips.dart';
import 'package:deckforge/shared/ui/slab_strip.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:material_ui/material_ui.dart';

/// One commander in the deck finder: its art, name, type line, whether a
/// copy is free, and its colours.
class CommanderRow extends StatelessWidget {
  /// Creates a row for [option].
  const CommanderRow({
    required this.option,
    required this.first,
    required this.last,
    required this.onTap,
    super.key,
  });

  /// The commander.
  final CommanderOption option;

  /// Whether it's the top row of its list.
  final bool first;

  /// Whether it's the bottom row of its list.
  final bool last;

  /// Called when the row is tapped.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shapes = LabShapes.of(context);
    final text = LabThemes.slab.textTheme;
    final data = option.data;
    return SlabStrip(
      first: first,
      last: last,
      onTap: onTap,
      child: Row(
        spacing: shapes.gap,
        children: [
          ArtThumb(url: data.artUrl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(option.card.name, style: text.bodyLarge),
                if (data.typeLine.isNotEmpty)
                  Text(
                    data.typeLine,
                    style: text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                CopiesLine(option: option),
              ],
            ),
          ),
          ColourPips(colorIdentity: option.colorIdentity),
        ],
      ),
    );
  }
}

/// Whether a commander has a free copy, or which of your decks hold it.
///
/// Said in words, with an icon, so its colour is never the only sign.
class CopiesLine extends StatelessWidget {
  /// Creates the line for [option].
  const CopiesLine({required this.option, super.key});

  /// The commander.
  final CommanderOption option;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final style = LabThemes.slab.textTheme.bodySmall;
    final free = option.isFree;
    final ink = free ? colors.successOnSlab : colors.onSlabMuted;
    return Row(
      spacing: shapes.tightGap,
      children: [
        Icon(
          free ? Icons.check_circle_outline : Icons.inventory_2_outlined,
          size: style?.fontSize,
          color: ink,
        ),
        Expanded(
          child: Text(
            free
                ? l.finderFreeCopies(option.freeCopies)
                : l.finderInDeck(option.decks.join(', ')),
            style: style?.copyWith(color: ink),
          ),
        ),
      ],
    );
  }
}

/// A commander's art, cropped to a small landscape thumbnail, or a plain
/// placeholder while there's no picture.
class ArtThumb extends StatelessWidget {
  /// Creates a thumbnail of the art at [url].
  const ArtThumb({required this.url, super.key});

  /// The art crop's address, or empty.
  final String url;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final placeholder = ColoredBox(
      color: colors.console,
      child: Icon(Icons.shield_outlined, color: colors.onFloorMuted),
    );
    return ClipRRect(
      borderRadius: shapes.control,
      child: SizedBox(
        width: shapes.gutter * 4,
        height: shapes.gutter * 3,
        child: url.isEmpty
            ? placeholder
            : Image.network(
                url,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
