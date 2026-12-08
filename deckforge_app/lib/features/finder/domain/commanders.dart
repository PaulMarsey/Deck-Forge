import 'dart:math' as math;

import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:flutter/foundation.dart';

/// A card in the collection that can lead a Commander deck.
@immutable
class CommanderOption {
  /// Creates an option.
  const CommanderOption({
    required this.card,
    required this.data,
    required this.freeCopies,
    required this.decks,
  });

  /// The card as it sits in the collection.
  final CollectionCard card;

  /// What Scryfall says about it.
  final CardData data;

  /// Copies that aren't in any of your decks.
  final int freeCopies;

  /// Names of your decks holding a copy.
  final List<String> decks;

  /// Whether a copy is free to build a new deck around.
  bool get isFree => freeCopies > 0;

  /// Its colour identity in WUBRG order; empty for colourless.
  String get colorIdentity => data.colorIdentity;

  @override
  bool operator ==(Object other) =>
      other is CommanderOption &&
      other.card == card &&
      other.data == data &&
      other.freeCopies == freeCopies &&
      listEquals(other.decks, decks);

  @override
  int get hashCode =>
      Object.hash(card, data, freeCopies, Object.hashAll(decks));
}

/// Every card in [collection] that [book] says can lead a Commander deck
/// and isn't banned: free ones first, then A to Z.
///
/// A copy is free if it isn't in one of your decks, the same rule the
/// website's deck finder uses, so a commander sleeved in a deck already is
/// listed but marked as needing to move.
List<CommanderOption> commandersIn(Collection collection, CardBook book) {
  final inDecks = copiesInDecks(collection);
  final options = [
    for (final card in collection.cards.values)
      if (book.cards[card.key] case final data?
          when data.canCommand && data.commanderLegal)
        CommanderOption(
          card: card,
          data: data,
          freeCopies: math.max(0, card.copies - (inDecks[card.key] ?? 0)),
          decks: [
            for (final deck in collection.decks)
              if (deck.cards.containsKey(card.key)) deck.name,
          ],
        ),
  ];
  return options..sort((a, b) {
    if (a.isFree != b.isFree) return a.isFree ? -1 : 1;
    return a.card.name.toLowerCase().compareTo(b.card.name.toLowerCase());
  });
}

/// Copies of each card held in your decks, by card key.
Map<String, int> copiesInDecks(Collection collection) {
  final inDecks = <String, int>{};
  for (final deck in collection.decks) {
    for (final MapEntry(:key, :value) in deck.cards.entries) {
      inDecks[key] = (inDecks[key] ?? 0) + value;
    }
  }
  return inDecks;
}

/// Copies of each card that aren't in any of your decks, by card key.
/// Cards with no free copy are left out.
Map<String, int> freeCopiesOf(Collection collection) {
  final inDecks = copiesInDecks(collection);
  return {
    for (final card in collection.cards.values)
      if (card.copies - (inDecks[card.key] ?? 0) > 0)
        card.key: card.copies - (inDecks[card.key] ?? 0),
  };
}
