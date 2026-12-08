import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:deckforge/features/finder/domain/ranking.dart';
import 'package:flutter_test/flutter_test.dart';

CommanderOption _option(String name, {bool free = true}) =>
    CommanderOption(
      card: CollectionCard(key: name.toLowerCase(), name: name, copies: 1),
      data: CardData(name: name, canCommand: true),
      freeCopies: free ? 1 : 0,
      decks: free ? const [] : const ['A deck'],
    );

final DateTime _at = DateTime.utc(2026, 12, 8);

EdhrecEntry _deck(List<String> cards, {int decks = 0}) => EdhrecEntry(
  checkedAt: _at,
  deck: AverageDeck(cards: cards, deckCount: decks),
);

void main() {
  const free = {'sol ring': 2, 'arcane signet': 1, 'counterspell': 1};
  const owned = {'sol ring', 'arcane signet', 'counterspell', 'rhystic study'};

  group('matchDeck', () {
    test('counts only free copies as owned', () {
      final match = matchDeck(
        const AverageDeck(
          cards: ['Sol Ring', 'Counterspell', 'Rhystic Study', 'Brainstorm'],
        ),
        free,
        owned,
      );
      expect(match.owned, ['Sol Ring', 'Counterspell']);
      expect(match.toBuy, ['Rhystic Study', 'Brainstorm']);
      expect(match.inYourDecks, {'Rhystic Study'});
      expect(match.total, 4);
      expect(match.ownedShare, 0.5);
    });
  });

  group('rankCommanders', () {
    final options = [
      _option('Alpha'),
      _option('Bravo'),
      _option('Charlie'),
      _option('Delta'),
      _option('Echo', free: false),
    ];
    final book = EdhrecBook.empty.adding({
      // Alpha: 1 of 3 owned, 2 to buy.
      'alpha': _deck(['Sol Ring', 'Brainstorm', 'Ponder'], decks: 50),
      // Bravo: 2 of 4 owned, 2 to buy.
      'bravo': _deck(
        ['Sol Ring', 'Counterspell', 'Opt', 'Ponder'],
        decks: 900,
      ),
      // Charlie: EDHREC has no average deck.
      'charlie': EdhrecEntry(checkedAt: _at),
      // Delta: not checked. Echo: 3 of 3 owned, but the commander's in a
      // deck, so it counts as one to buy.
      'echo': _deck(['Sol Ring', 'Arcane Signet', 'Counterspell']),
    });
    List<String> order(FinderSort sort) => [
      for (final commander in rankCommanders(
        options,
        book,
        free,
        owned,
        sort,
      ))
        commander.option.card.name,
    ];

    test('fewest to buy first, ties going to the most owned', () {
      expect(order(FinderSort.fewestToBuy), [
        'Echo',
        'Bravo',
        'Alpha',
        'Charlie',
        'Delta',
      ]);
    });

    test('the biggest share owned first', () {
      expect(order(FinderSort.mostOwned), [
        'Echo',
        'Bravo',
        'Alpha',
        'Charlie',
        'Delta',
      ]);
    });

    test('the most decks on EDHREC first', () {
      expect(order(FinderSort.popular), [
        'Bravo',
        'Alpha',
        'Echo',
        'Charlie',
        'Delta',
      ]);
    });

    test('by name, data or not', () {
      expect(order(FinderSort.name), [
        'Alpha',
        'Bravo',
        'Charlie',
        'Delta',
        'Echo',
      ]);
    });

    test('a commander only in a deck counts itself as one to buy', () {
      final echo = rankCommanders(
        options,
        book,
        free,
        owned,
        FinderSort.name,
      ).last;
      expect(echo.match!.toBuy, isEmpty);
      expect(echo.toBuy, 1);
    });
  });
}
