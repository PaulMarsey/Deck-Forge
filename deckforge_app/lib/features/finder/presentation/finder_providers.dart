import 'package:deckforge/core/clock.dart';
import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/presentation/card_lookup_notifier.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/presentation/collection_notifier.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:deckforge/features/edhrec/presentation/edhrec_notifier.dart';
import 'package:deckforge/features/finder/domain/commander_query.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:deckforge/features/finder/domain/ranking.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the deck finder shows: the search text, the colours a commander
/// must have, and the order.
@immutable
class FinderFilter {
  /// Creates a filter.
  const FinderFilter({
    this.text = '',
    this.colours = const {},
    this.sort = FinderSort.fewestToBuy,
  });

  /// The search box's text.
  final String text;

  /// Colour letters every listed commander must have.
  final Set<String> colours;

  /// The order commanders are listed in.
  final FinderSort sort;

  /// Whether anything narrows the list down.
  bool get narrows => text.trim().isNotEmpty || colours.isNotEmpty;

  /// A copy with the given fields replaced.
  FinderFilter copyWith({
    String? text,
    Set<String>? colours,
    FinderSort? sort,
  }) => FinderFilter(
    text: text ?? this.text,
    colours: colours ?? this.colours,
    sort: sort ?? this.sort,
  );

  @override
  bool operator ==(Object other) =>
      other is FinderFilter &&
      other.text == text &&
      setEquals(other.colours, colours) &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(text, Object.hashAllUnordered(colours), sort);
}

/// The deck finder's filter.
final finderFilterProvider =
    NotifierProvider<FinderFilterNotifier, FinderFilter>(
      FinderFilterNotifier.new,
    );

/// Owns the deck finder's filter.
class FinderFilterNotifier extends Notifier<FinderFilter> {
  @override
  FinderFilter build() => const FinderFilter();

  /// Searches for [text].
  void search(String text) => state = state.copyWith(text: text);

  /// Lists commanders in [sort] order.
  void sortBy(FinderSort sort) => state = state.copyWith(sort: sort);

  /// Adds [letter] to the colours a commander must have, or takes it away.
  void toggleColour(String letter) {
    final colours = {...state.colours};
    if (!colours.remove(letter)) colours.add(letter);
    state = state.copyWith(colours: Set.unmodifiable(colours));
  }
}

/// Every commander in the collection that card data has been found for.
///
/// Worked out on read, so it follows the collection and each batch of card
/// data as it arrives.
final commanderOptionsProvider = Provider<List<CommanderOption>>((ref) {
  final collection = ref.watch(collectionProvider).value ?? Collection.empty;
  final book = ref.watch(cardBookProvider).value ?? CardBook.empty;
  return commandersIn(collection, book);
});

/// The commanders with what EDHREC said, in the filter's order.
final rankedCommandersProvider = Provider<List<RankedCommander>>((ref) {
  final collection = ref.watch(collectionProvider).value ?? Collection.empty;
  final book = ref.watch(edhrecBookProvider).value ?? EdhrecBook.empty;
  final sort = ref.watch(finderFilterProvider.select((f) => f.sort));
  return rankCommanders(
    ref.watch(commanderOptionsProvider),
    book,
    freeCopiesOf(collection),
    collection.cards.keys.toSet(),
    sort,
  );
});

/// The ranked commanders the filter lets through, in the same order.
final visibleCommandersProvider = Provider<List<RankedCommander>>((ref) {
  final ranked = ref.watch(rankedCommandersProvider);
  final filter = ref.watch(finderFilterProvider);
  final query = CommanderQuery.parse(filter.text);
  return [
    for (final commander in ranked)
      if (filter.colours.every(commander.option.colorIdentity.contains) &&
          query.matches(
            commander.option,
            themes: [
              for (final theme in commander.deck?.themes ?? const <Never>[])
                theme.name,
            ],
          ))
        commander,
  ];
});

/// How many commanders EDHREC hasn't been asked about lately.
final uncheckedCommanderCountProvider = Provider<int>((ref) {
  final book = ref.watch(edhrecBookProvider).value ?? EdhrecBook.empty;
  final names = [
    for (final option in ref.watch(commanderOptionsProvider)) option.card.name,
  ];
  return commandersToCheck(names, book, ref.watch(clockProvider)()).length;
});
