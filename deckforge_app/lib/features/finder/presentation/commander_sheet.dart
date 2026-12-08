import 'package:deckforge/features/finder/domain/ranking.dart';
import 'package:deckforge/features/finder/presentation/commander_row.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/colour_pips.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a sheet showing [commander]'s card, rules text, your copies and
/// how EDHREC's average deck for it compares with your cards.
Future<void> showCommanderSheet(
  BuildContext context,
  RankedCommander commander,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: LabColors.of(context).slab,
    builder: (context) => Theme(
      data: LabThemes.slab,
      child: CommanderSheet(commander: commander),
    ),
  );
}

/// A commander up close: the whole card, its rules text, your copies, and
/// EDHREC's average deck split into what you have and what you'd need.
class CommanderSheet extends StatelessWidget {
  /// Creates the sheet for [commander].
  const CommanderSheet({required this.commander, super.key});

  /// The commander.
  final RankedCommander commander;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final text = Theme.of(context).textTheme;
    final option = commander.option;
    final data = option.data;
    final muted = text.bodySmall?.copyWith(color: colors.onSlabMuted);
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        shapes.slabPadding,
        0,
        shapes.slabPadding,
        shapes.slabPadding,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: shapes.contentMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: shapes.gap,
            children: [
              if (data.imageUrl.isNotEmpty) _CardPicture(url: data.imageUrl),
              Row(
                spacing: shapes.gap,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(option.card.name, style: text.titleLarge),
                    ),
                  ),
                  ColourPips(colorIdentity: option.colorIdentity),
                ],
              ),
              if (data.typeLine.isNotEmpty)
                Text(data.typeLine, style: text.bodySmall),
              if (data.oracleText.isNotEmpty) Text(data.oracleText),
              CopiesLine(option: option),
              if (data.artist.isNotEmpty)
                Text(l.finderArtBy(data.artist), style: muted),
              Semantics(
                header: true,
                child: Text(
                  l.finderAverageDeckHeading,
                  style: text.titleMedium,
                ),
              ),
              ..._averageDeck(context, muted),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _averageDeck(BuildContext context, TextStyle? muted) {
    final l = AppLocalizations.of(context);
    final match = commander.match;
    final deck = commander.deck;
    if (commander.entry == null) return [Text(l.finderNotChecked)];
    if (match == null || deck == null) return [Text(l.finderNoAverageDeck)];
    return [
      OwnedLine(match: match),
      if (deck.deckCount > 0)
        Text(l.finderDecksOnEdhrec(deck.deckCount), style: muted),
      if (deck.themes.isNotEmpty)
        Text(
          l.finderThemes([for (final t in deck.themes) t.name].join(', ')),
          style: muted,
        ),
      _CardList(
        title: l.finderFromCollection(match.owned.length),
        names: match.owned,
      ),
      _CardList(
        title: l.finderToBuyList(match.toBuy.length),
        names: [
          for (final name in match.toBuy)
            if (match.inYourDecks.contains(name))
              l.finderInADeck(name)
            else
              name,
        ],
      ),
    ];
  }
}

/// A list of card names that opens and closes.
class _CardList extends StatelessWidget {
  const _CardList({required this.title, required this.names});

  final String title;
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final shapes = LabShapes.of(context);
    return ExpansionTile(
      title: Text(title),
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsetsDirectional.only(bottom: shapes.gap),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      collapsedShape: const Border(),
      children: [for (final name in names) Text(name)],
    );
  }
}

class _CardPicture extends StatelessWidget {
  const _CardPicture({required this.url});

  final String url;

  // A Magic card's proportions: 63 × 88 mm.
  static const double _aspect = 63 / 88;

  @override
  Widget build(BuildContext context) {
    final shapes = LabShapes.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: shapes.gutter * 18),
        child: AspectRatio(
          aspectRatio: _aspect,
          child: ClipRRect(
            borderRadius: shapes.slab,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
