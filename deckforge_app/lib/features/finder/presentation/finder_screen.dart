import 'dart:async';

import 'package:deckforge/features/cards/presentation/card_lookup_notifier.dart';
import 'package:deckforge/features/collection/presentation/collection_notifier.dart';
import 'package:deckforge/features/edhrec/presentation/edhrec_notifier.dart';
import 'package:deckforge/features/finder/domain/ranking.dart';
import 'package:deckforge/features/finder/presentation/commander_row.dart';
import 'package:deckforge/features/finder/presentation/commander_sheet.dart';
import 'package:deckforge/features/finder/presentation/finder_providers.dart';
import 'package:deckforge/features/finder/presentation/lookup_status.dart';
import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/feedback/haptics.dart';
import 'package:deckforge/shared/ui/colour_pips.dart';
import 'package:deckforge/shared/ui/lab_slab.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_haptics.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The deck finder: every commander in your collection, ranked by how much
/// of EDHREC's average deck for it you already own.
///
/// Opening it looks up any cards Scryfall hasn't been asked about, then
/// checks commanders against EDHREC; the list fills in as answers arrive.
class FinderScreen extends ConsumerStatefulWidget {
  /// Creates the deck finder.
  const FinderScreen({super.key});

  @override
  ConsumerState<FinderScreen> createState() => _FinderScreenState();
}

class _FinderScreenState extends ConsumerState<FinderScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_catchUp()));
  }

  /// Looks up new cards, then checks commanders EDHREC hasn't been asked
  /// about lately.
  Future<void> _catchUp() async {
    if (!mounted) return;
    await ref.read(cardLookupProvider.notifier).lookUpMissing();
    if (!mounted) return;
    await ref.read(edhrecCheckProvider.notifier).checkMissing();
  }

  @override
  Widget build(BuildContext context) {
    // Card data that arrives while the finder is open (after an import,
    // say) brings new commanders, so check those against EDHREC too.
    ref.listen(cardLookupProvider, (previous, next) {
      if (previous is LookupRunning && next is! LookupRunning) {
        unawaited(ref.read(edhrecCheckProvider.notifier).checkMissing());
      }
    });
    final collection = ref.watch(collectionProvider);
    return switch (collection) {
      AsyncData(:final value) when value.isEmpty => const _NoCollection(),
      AsyncData() => const _FinderList(),
      AsyncError() => const _NoCollection(),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _NoCollection extends StatelessWidget {
  const _NoCollection();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return LabPage(
      children: [
        LabSlab(
          title: l.finderEmptyTitle,
          children: [
            Text(l.finderEmptyBody),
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

class _FinderList extends ConsumerWidget {
  const _FinderList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final shapes = LabShapes.of(context);
    final all = ref.watch(commanderOptionsProvider);
    final visible = ref.watch(visibleCommandersProvider);
    final filter = ref.watch(finderFilterProvider);
    final lookup = ref.watch(cardLookupProvider);
    final showLookup = lookupNeedsShowing(
      lookup,
      ref.watch(unlookedCardCountProvider),
    );
    // While cards are still being looked up, an EDHREC check follows on
    // its own, so there's no need to offer one.
    final showEdhrec =
        ref.watch(edhrecCheckProvider) is! EdhrecCheckIdle ||
        (ref.watch(uncheckedCommanderCountProvider) > 0 &&
            lookup is! LookupRunning);
    final free = [
      for (final commander in visible)
        if (commander.option.isFree) commander,
    ];
    final held = [
      for (final commander in visible)
        if (!commander.option.isFree) commander,
    ];
    return CustomScrollView(
      slivers: [
        _Padded(
          child: _FinderHeader(
            total: all.length,
            free: all.where((option) => option.isFree).length,
          ),
        ),
        if (showLookup) const _Padded(child: LookupStatusSlab()),
        if (showEdhrec) const _Padded(child: EdhrecStatusSlab()),
        if (visible.isEmpty)
          _Padded(
            child: _Note(
              text: filter.narrows ? l.finderNoMatches : l.finderNoneYet,
            ),
          ),
        if (free.isNotEmpty) ...[
          _Padded(child: _SectionHeading(title: l.finderFreeHeading)),
          _CommanderList(
            commanders: free,
            numbered: filter.sort != FinderSort.name,
          ),
        ],
        if (held.isNotEmpty) ...[
          _Padded(
            child: _SectionHeading(
              title: l.finderInDecksHeading,
              note: l.finderInDecksNote,
            ),
          ),
          _CommanderList(commanders: held, numbered: false),
        ],
        _Padded(child: _Note(text: l.finderNext)),
        SliverToBoxAdapter(child: SizedBox(height: shapes.gutter)),
      ],
    );
  }
}

/// A box sliver centred and capped in width, with a gutter above it.
class _Padded extends StatelessWidget {
  const _Padded({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gutter = LabShapes.of(context).gutter;
    return SliverPadding(
      padding: EdgeInsetsDirectional.fromSTEB(gutter, gutter, gutter, 0),
      sliver: SliverToBoxAdapter(child: ContentColumn(child: child)),
    );
  }
}

class _FinderHeader extends ConsumerWidget {
  const _FinderHeader({required this.total, required this.free});

  final int total;
  final int free;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final shapes = LabShapes.of(context);
    final filter = ref.watch(finderFilterProvider);
    final notifier = ref.read(finderFilterProvider.notifier);
    void feel() => fireHaptic(ref, LabHaptics.of(context).select);
    return LabSlab(
      title: l.finderHeading,
      children: [
        Text(l.finderIntro),
        Text(l.finderSummary(total, free)),
        TextField(
          onChanged: notifier.search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: l.finderSearch,
          ),
        ),
        Semantics(
          container: true,
          label: l.finderColours,
          child: Wrap(
            spacing: shapes.tightGap,
            runSpacing: shapes.tightGap,
            children: [
              for (final letter in const ['W', 'U', 'B', 'R', 'G'])
                FilterChip(
                  label: ColourPips(colorIdentity: letter),
                  tooltip: colourName(l, letter),
                  selected: filter.colours.contains(letter),
                  onSelected: (_) {
                    feel();
                    notifier.toggleColour(letter);
                  },
                ),
            ],
          ),
        ),
        Semantics(
          container: true,
          label: l.finderSortLabel,
          child: Wrap(
            spacing: shapes.tightGap,
            runSpacing: shapes.tightGap,
            children: [
              for (final sort in FinderSort.values)
                ChoiceChip(
                  label: Text(sortName(l, sort)),
                  selected: filter.sort == sort,
                  onSelected: (_) {
                    feel();
                    notifier.sortBy(sort);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the deck finder calls [sort].
String sortName(AppLocalizations l, FinderSort sort) => switch (sort) {
  FinderSort.fewestToBuy => l.finderSortFewest,
  FinderSort.mostOwned => l.finderSortOwned,
  FinderSort.popular => l.finderSortPopular,
  FinderSort.name => l.finderSortName,
};

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final text = Theme.of(context).textTheme;
    final detail = note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: LabShapes.of(context).tightGap,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.titleMedium?.copyWith(color: colors.onFloor),
          ),
        ),
        if (detail != null)
          Text(
            detail,
            style: text.bodySmall?.copyWith(color: colors.onFloorMuted),
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: colors.onFloorMuted),
    );
  }
}

class _CommanderList extends ConsumerWidget {
  const _CommanderList({required this.commanders, required this.numbered});

  final List<RankedCommander> commanders;

  /// Whether rows that EDHREC has ranked show their place.
  final bool numbered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gutter = LabShapes.of(context).gutter;
    return SliverPadding(
      padding: EdgeInsetsDirectional.fromSTEB(gutter, gutter / 2, gutter, 0),
      sliver: SliverList.builder(
        itemCount: commanders.length,
        itemBuilder: (context, i) {
          final commander = commanders[i];
          return ContentColumn(
            child: CommanderRow(
              commander: commander,
              rank: numbered && commander.match != null ? i + 1 : null,
              first: i == 0,
              last: i == commanders.length - 1,
              onTap: () {
                fireHaptic(ref, LabHaptics.of(context).select);
                unawaited(showCommanderSheet(context, commander));
              },
            ),
          );
        },
      ),
    );
  }
}
