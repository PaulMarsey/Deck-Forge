import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/presentation/collection_notifier.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/lab_slab.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Every card you own, searchable.
class CollectionScreen extends ConsumerWidget {
  /// Creates the collection screen.
  const CollectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collection = ref.watch(collectionProvider);
    return switch (collection) {
      AsyncData(:final value) when value.isEmpty => const _EmptyCollection(),
      AsyncData(:final value) => _CollectionList(collection: value),
      AsyncError() => const _EmptyCollection(),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _EmptyCollection extends StatelessWidget {
  const _EmptyCollection();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return LabPage(
      children: [
        LabSlab(
          title: l.collectionEmptyTitle,
          children: [
            Text(l.collectionEmptyBody),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                onPressed: () => context.go('/upload'),
                child: Text(l.collectionGoUpload),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CollectionList extends ConsumerWidget {
  const _CollectionList({required this.collection});

  final Collection collection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final shapes = LabShapes.of(context);
    final cards = ref.watch(visibleCardsProvider);
    final search = ref.read(collectionQueryProvider.notifier);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.all(shapes.gutter),
          sliver: SliverToBoxAdapter(
            child: _Column(
              child: LabSlab(
                title: l.collectionTitle,
                children: [
                  Text(
                    l.collectionSummary(
                      collection.uniqueCount,
                      collection.copyCount,
                    ),
                  ),
                  TextField(
                    onChanged: (text) => search.query = text,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l.collectionSearch,
                    ),
                  ),
                  if (cards.isEmpty) Text(l.collectionNoMatches),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsetsDirectional.fromSTEB(
            shapes.gutter,
            0,
            shapes.gutter,
            shapes.gutter,
          ),
          sliver: SliverList.builder(
            itemCount: cards.length,
            itemBuilder: (context, i) => _Column(
              child: CardRow(
                card: cards[i],
                decks: collection.decksHolding(cards[i].key),
                first: i == 0,
                last: i == cards.length - 1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: LabShapes.of(context).contentMaxWidth,
        ),
        child: child,
      ),
    );
  }
}

/// One card in the collection list: a strip of slab with its name, what it
/// is or where it's kept, and how many copies you have.
class CardRow extends StatelessWidget {
  /// Creates a row for [card], held in [decks] ManaBox decks.
  const CardRow({
    required this.card,
    required this.decks,
    required this.first,
    required this.last,
    super.key,
  });

  /// The card.
  final CollectionCard card;

  /// How many ManaBox decks hold it.
  final int decks;

  /// Whether it's the top row, which gets the slab's top corners.
  final bool first;

  /// Whether it's the bottom row, which gets the slab's bottom corners.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final corner = Radius.circular(shapes.slabRadius);
    final rim = BorderSide(color: colors.consoleEdge, width: shapes.rimWidth);
    final details = [
      if (card.typeLine.isNotEmpty) card.typeLine,
      if (card.binders.isNotEmpty) card.binders.keys.join(', '),
      if (decks > 0) l.collectionInDecks(decks),
    ].join(' · ');
    final text = LabThemes.slab.textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slab,
        borderRadius: BorderRadius.vertical(
          top: first ? corner : Radius.zero,
          bottom: last ? corner : Radius.zero,
        ),
        // Rim-coloured sides only: Flutter can't round a border whose
        // sides differ in colour, so the hairline between rows is its own
        // strip below.
        border: Border(
          left: rim,
          right: rim,
          top: first ? rim : BorderSide.none,
          bottom: last ? rim : BorderSide.none,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: shapes.slabPadding,
              vertical: shapes.gap,
            ),
            child: Row(
              spacing: shapes.gap,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(card.name, style: text.bodyLarge),
                      if (details.isNotEmpty)
                        Text(details, style: text.bodySmall),
                    ],
                  ),
                ),
                Text(l.collectionCopies(card.copies), style: text.titleMedium),
              ],
            ),
          ),
          if (!last)
            SizedBox(
              height: shapes.rimWidth,
              child: ColoredBox(color: colors.slabHairline),
            ),
        ],
      ),
    );
  }
}
