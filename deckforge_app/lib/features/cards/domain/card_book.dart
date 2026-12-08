import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:flutter/foundation.dart';

/// Every card Deckforge has looked up: the ones Scryfall knew, and the
/// names it didn't recognise, so they aren't asked about again.
@immutable
class CardBook {
  /// Creates a card book.
  const CardBook({this.cards = const {}, this.unknown = const {}});

  /// Nothing looked up yet.
  static const CardBook empty = CardBook();

  /// Card data by card key.
  final Map<String, CardData> cards;

  /// Keys of cards Scryfall didn't recognise.
  final Set<String> unknown;

  /// Whether the card with [key] has been looked up, found or not.
  bool hasLookedUp(String key) =>
      cards.containsKey(key) || unknown.contains(key);

  /// This book with [found] added and [notFound] keys marked unknown.
  ///
  /// A key that turns up in [found] stops being unknown.
  CardBook adding(Iterable<CardData> found, Iterable<String> notFound) {
    final cards = {...this.cards};
    for (final card in found) {
      cards[card.key] = card;
    }
    final unknown = {...this.unknown, ...notFound}
      ..removeWhere(cards.containsKey);
    return CardBook(
      cards: Map.unmodifiable(cards),
      unknown: Set.unmodifiable(unknown),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CardBook &&
      mapEquals(other.cards, cards) &&
      setEquals(other.unknown, unknown);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(cards.values),
    Object.hashAllUnordered(unknown),
  );
}

/// Basic lands, which never need looking up.
const Set<String> basicLandKeys = {
  'plains',
  'island',
  'swamp',
  'mountain',
  'forest',
  'wastes',
  'snow-covered plains',
  'snow-covered island',
  'snow-covered swamp',
  'snow-covered mountain',
  'snow-covered forest',
};

/// Names of the cards in [collection] that [book] hasn't looked up yet.
///
/// Mythics and rares come first, since that's where most commanders are,
/// so on a big collection they show up in the deck finder soonest.
List<String> namesToLookUp(Collection collection, CardBook book) {
  final cards =
      [
        for (final card in collection.cards.values)
          if (!book.hasLookedUp(card.key) && !basicLandKeys.contains(card.key))
            card,
      ]..sort((a, b) {
        final byRarity = _rarityRank(a.rarity).compareTo(_rarityRank(b.rarity));
        return byRarity != 0 ? byRarity : a.name.compareTo(b.name);
      });
  return [for (final card in cards) card.name];
}

int _rarityRank(String rarity) => switch (rarity) {
  'mythic' => 0,
  'rare' => 1,
  'uncommon' => 2,
  _ => 3,
};
