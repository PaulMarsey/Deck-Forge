import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:flutter/foundation.dart';

/// How a commander's average deck compares with your collection.
@immutable
class DeckMatch {
  /// Creates a match.
  const DeckMatch({
    required this.owned,
    required this.toBuy,
    required this.inYourDecks,
  });

  /// Cards in the average deck you have a free copy of.
  final List<String> owned;

  /// Cards in the average deck to buy or proxy, including ones whose every
  /// copy is in one of your decks.
  final List<String> toBuy;

  /// Of [toBuy], the ones you own but have in your decks.
  final Set<String> inYourDecks;

  /// Cards in the average deck, not counting the commander or basic lands.
  int get total => owned.length + toBuy.length;

  /// The share of the average deck you have free, from 0 to 1.
  double get ownedShare => total == 0 ? 0 : owned.length / total;

  @override
  bool operator ==(Object other) =>
      other is DeckMatch &&
      listEquals(other.owned, owned) &&
      listEquals(other.toBuy, toBuy) &&
      setEquals(other.inYourDecks, inYourDecks);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(owned),
    Object.hashAll(toBuy),
    Object.hashAllUnordered(inYourDecks),
  );
}

/// Compares [deck] with your cards: a card counts as yours only if a copy
/// is free (see [freeCopiesOf]), the same rule as the website, so cards
/// sleeved in another deck count as ones to buy.
DeckMatch matchDeck(
  AverageDeck deck,
  Map<String, int> freeCopies,
  Set<String> ownedKeys,
) {
  final owned = <String>[];
  final toBuy = <String>[];
  final inYourDecks = <String>{};
  for (final name in deck.cards) {
    final key = cardKey(name);
    if ((freeCopies[key] ?? 0) > 0) {
      owned.add(name);
    } else {
      toBuy.add(name);
      if (ownedKeys.contains(key)) inYourDecks.add(name);
    }
  }
  return DeckMatch(
    owned: List.unmodifiable(owned),
    toBuy: List.unmodifiable(toBuy),
    inYourDecks: Set.unmodifiable(inYourDecks),
  );
}

/// A commander with what EDHREC said about it, if it's been asked.
@immutable
class RankedCommander {
  /// Creates a ranked commander.
  const RankedCommander({required this.option, this.entry, this.match});

  /// The commander.
  final CommanderOption option;

  /// What EDHREC said, or null if it hasn't been asked yet.
  final EdhrecEntry? entry;

  /// How its average deck compares with your cards, if it has one.
  final DeckMatch? match;

  /// Its average deck, if EDHREC has one.
  AverageDeck? get deck => entry?.deck;

  /// Cards to buy or proxy for a deck like EDHREC's average, counting the
  /// commander itself when no copy of it is free.
  int get toBuy => (match?.toBuy.length ?? 0) + (option.isFree ? 0 : 1);

  @override
  bool operator ==(Object other) =>
      other is RankedCommander &&
      other.option == option &&
      other.entry == entry &&
      other.match == match;

  @override
  int get hashCode => Object.hash(option, entry, match);
}

/// The orders the deck finder can list commanders in.
enum FinderSort {
  /// The fewest cards to buy or proxy first: decks you could trial now.
  fewestToBuy,

  /// The biggest share of the average deck owned first.
  mostOwned,

  /// The most decks on EDHREC first.
  popular,

  /// A to Z.
  name,
}

/// [options] with what [book] knows, in [sort] order. Commanders EDHREC
/// hasn't been asked about, or has no average deck for, go after the rest
/// in every order but by name.
List<RankedCommander> rankCommanders(
  List<CommanderOption> options,
  EdhrecBook book,
  Map<String, int> freeCopies,
  Set<String> ownedKeys,
  FinderSort sort,
) {
  RankedCommander withEdhrec(CommanderOption option) {
    final entry = book.entryFor(option.card.name);
    final deck = entry?.deck;
    return RankedCommander(
      option: option,
      entry: entry,
      match: deck == null ? null : matchDeck(deck, freeCopies, ownedKeys),
    );
  }

  final ranked = [for (final option in options) withEdhrec(option)];
  int byName(RankedCommander a, RankedCommander b) => a.option.card.name
      .toLowerCase()
      .compareTo(b.option.card.name.toLowerCase());
  int withoutDataLast(RankedCommander a, RankedCommander b) =>
      (a.match == null ? 1 : 0).compareTo(b.match == null ? 1 : 0);
  int compare(RankedCommander a, RankedCommander b) {
    final data = withoutDataLast(a, b);
    return switch (sort) {
      FinderSort.name => byName(a, b),
      FinderSort.fewestToBuy when data != 0 => data,
      FinderSort.fewestToBuy =>
        _first([
          a.toBuy.compareTo(b.toBuy),
          (b.match?.owned.length ?? 0).compareTo(a.match?.owned.length ?? 0),
          byName(a, b),
        ]),
      FinderSort.mostOwned when data != 0 => data,
      FinderSort.mostOwned =>
        _first([
          (b.match?.ownedShare ?? 0).compareTo(a.match?.ownedShare ?? 0),
          a.toBuy.compareTo(b.toBuy),
          byName(a, b),
        ]),
      FinderSort.popular =>
        _first([
          (b.deck?.deckCount ?? 0).compareTo(a.deck?.deckCount ?? 0),
          data,
          byName(a, b),
        ]),
    };
  }

  return ranked..sort(compare);
}

/// The first comparison that isn't a tie.
int _first(List<int> comparisons) => comparisons.firstWhere(
  (comparison) => comparison != 0,
  orElse: () => 0,
);
