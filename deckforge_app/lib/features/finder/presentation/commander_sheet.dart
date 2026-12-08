import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:deckforge/features/finder/presentation/commander_row.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/colour_pips.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a sheet showing [option]'s card, rules text and your copies.
Future<void> showCommanderSheet(BuildContext context, CommanderOption option) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: LabColors.of(context).slab,
    builder: (context) => Theme(
      data: LabThemes.slab,
      child: CommanderSheet(option: option),
    ),
  );
}

/// A commander up close: the whole card, its rules text and your copies.
class CommanderSheet extends StatelessWidget {
  /// Creates the sheet for [option].
  const CommanderSheet({required this.option, super.key});

  /// The commander.
  final CommanderOption option;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final text = Theme.of(context).textTheme;
    final data = option.data;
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
                Text(
                  l.finderArtBy(data.artist),
                  style: text.bodySmall?.copyWith(color: colors.onSlabMuted),
                ),
            ],
          ),
        ),
      ),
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
