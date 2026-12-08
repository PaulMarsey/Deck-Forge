import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/presentation/card_lookup_notifier.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/presentation/collection_notifier.dart';
import 'package:deckforge/features/finder/domain/commander_query.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the deck finder is filtered by: the search text and the colours
/// a commander must have.
@immutable
class FinderFilter {
  /// Creates a filter.
  const FinderFilter({this.text = '', this.colours = const {}});

  /// The search box's text.
  final String text;

  /// Colour letters every listed commander must have.
  final Set<String> colours;

  /// A copy with the given fields replaced.
  FinderFilter copyWith({String? text, Set<String>? colours}) =>
      FinderFilter(text: text ?? this.text, colours: colours ?? this.colours);

  @override
  bool operator ==(Object other) =>
      other is FinderFilter &&
      other.text == text &&
      setEquals(other.colours, colours);

  @override
  int get hashCode => Object.hash(text, Object.hashAllUnordered(colours));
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

/// The commanders the filter lets through, in the same order.
final visibleCommandersProvider = Provider<List<CommanderOption>>((ref) {
  final options = ref.watch(commanderOptionsProvider);
  final filter = ref.watch(finderFilterProvider);
  final query = CommanderQuery.parse(filter.text);
  return [
    for (final option in options)
      if (query.matches(option) &&
          filter.colours.every(option.colorIdentity.contains))
        option,
  ];
});
