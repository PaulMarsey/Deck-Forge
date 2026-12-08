import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:deckforge/features/finder/domain/ranking.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/colour_pips.dart';
import 'package:deckforge/shared/ui/slab_strip.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:material_ui/material_ui.dart';

/// One commander in the deck finder: its art and rank, name, type line,
/// whether a copy is free, how much of EDHREC's average deck you own, its
/// themes and its colours.
class CommanderRow extends StatelessWidget {
  /// Creates a row for [commander], showing [rank] if there is one.
  const CommanderRow({
    required this.commander,
    required this.first,
    required this.last,
    required this.onTap,
    this.rank,
    super.key,
  });

  /// The commander.
  final RankedCommander commander;

  /// Whether it's the top row of its list.
  final bool first;

  /// Whether it's the bottom row of its list.
  final bool last;

  /// Called when the row is tapped.
  final VoidCallback onTap;

  /// Its place in the ranking, or null when it isn't ranked.
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final shapes = LabShapes.of(context);
    final text = LabThemes.slab.textTheme;
    final option = commander.option;
    final data = option.data;
    final match = commander.match;
    final themes = commander.deck?.themes ?? const [];
    return SlabStrip(
      first: first,
      last: last,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: shapes.gap,
        children: [
          ArtThumb(url: data.artUrl, rank: rank),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: shapes.tightGap / 3,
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
                if (match != null)
                  OwnedLine(match: match)
                else if (commander.entry != null)
                  Text(l.finderNoAverageDeck, style: text.bodySmall),
                if (themes.isNotEmpty)
                  Text(
                    [for (final theme in themes.take(3)) theme.name].join(
                      ' · ',
                    ),
                    style: text.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          ColourPips(colorIdentity: option.colorIdentity),
        ],
      ),
    );
  }
}

/// How much of EDHREC's average deck you own: a bar, and the numbers in
/// words, which are what screen readers hear.
class OwnedLine extends StatelessWidget {
  /// Creates the line for [match].
  const OwnedLine({required this.match, super.key});

  /// How the average deck compares with your cards.
  final DeckMatch match;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final shapes = LabShapes.of(context);
    final style = LabThemes.slab.textTheme.labelMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: shapes.tightGap / 2,
      children: [
        Text(
          l.finderOwnedLine(
            match.owned.length,
            match.total,
            match.toBuy.length,
          ),
          style: style,
        ),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: shapes.control,
            child: LinearProgressIndicator(
              value: match.ownedShare,
              minHeight: shapes.tightGap,
            ),
          ),
        ),
      ],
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
/// placeholder while there's no picture, with its [rank] in the corner.
class ArtThumb extends StatelessWidget {
  /// Creates a thumbnail of the art at [url].
  const ArtThumb({required this.url, this.rank, super.key});

  /// The art crop's address, or empty.
  final String url;

  /// Its place in the ranking, or null when it isn't ranked.
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final place = rank;
    final placeholder = ColoredBox(
      color: colors.console,
      child: Icon(Icons.shield_outlined, color: colors.onFloorMuted),
    );
    return ClipRRect(
      borderRadius: shapes.control,
      child: SizedBox(
        width: shapes.gutter * 4,
        height: shapes.gutter * 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url.isEmpty)
              placeholder
            else
              Image.network(
                url,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => placeholder,
              ),
            if (place != null)
              PositionedDirectional(
                top: 0,
                start: 0,
                child: Semantics(
                  label: l.finderRankLabel(place),
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.console,
                        borderRadius: BorderRadiusDirectional.only(
                          bottomEnd: Radius.circular(shapes.controlRadius),
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsetsDirectional.symmetric(
                          horizontal: shapes.tightGap,
                          vertical: shapes.tightGap / 3,
                        ),
                        child: Text(
                          l.finderRank(place),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: colors.glowCore,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
