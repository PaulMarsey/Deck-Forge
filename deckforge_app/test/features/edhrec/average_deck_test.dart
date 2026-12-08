import 'package:deckforge/features/edhrec/data/edhrec_repository.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:flutter_test/flutter_test.dart';

/// A trimmed copy of EDHREC's average-deck page, in its current shape.
const String _page = '''
{
  "deck": {
    "commander": ["Meren of Clan Nel Toth"],
    "cards": {
      "Artifact": [["Arcane Signet", 1], ["Skullclamp", 1]],
      "Creature": [["Meren of Clan Nel Toth", 1], ["Spore Frog", 1]],
      "Land": [["Swamp", 9], ["Forest", 8], ["Overgrown Tomb", 1]],
      "Instant": [["Fire // Ice", 1]]
    }
  },
  "container": {"json_dict": {"card": {"num_decks": 23137}}},
  "panels": {
    "taglinks": [
      {"count": 1969, "slug": "reanimator", "value": "Reanimator"},
      {"count": 1442, "slug": "aristocrats", "value": "Aristocrats"}
    ]
  }
}
''';

void main() {
  group('edhrecSlug', () {
    test('matches the addresses EDHREC uses', () {
      expect(edhrecSlug('Meren of Clan Nel Toth'), 'meren-of-clan-nel-toth');
      expect(edhrecSlug("Atraxa, Praetors' Voice"), 'atraxa-praetors-voice');
      expect(edhrecSlug('Jötun Grunt'), 'jotun-grunt');
      expect(
        edhrecSlug('Esika, God of the Tree // The Prismatic Bridge'),
        'esika-god-of-the-tree',
      );
    });
  });

  group('parseAverageDeck', () {
    final deck = parseAverageDeck(_page, 'Meren of Clan Nel Toth');

    test('reads the cards without the commander or basic lands', () {
      expect(deck.cards, [
        'Arcane Signet',
        'Skullclamp',
        'Spore Frog',
        'Overgrown Tomb',
        'Fire',
      ]);
    });

    test('reads how many decks and the themes', () {
      expect(deck.deckCount, 23137);
      expect(deck.themes, const [
        EdhrecTheme(name: 'Reanimator', slug: 'reanimator'),
        EdhrecTheme(name: 'Aristocrats', slug: 'aristocrats'),
      ]);
    });

    test('reads the older shapes too', () {
      final lines = parseAverageDeck(
        '{"deck": ["1 Sol Ring", "2x Swords to Plowshares", "Opt"]}',
        'Talrand, Sky Summoner',
      );
      expect(lines.cards, ['Sol Ring', 'Swords to Plowshares', 'Opt']);
      final views = parseAverageDeck(
        '{"container": {"json_dict": {"cardlists": '
            '[{"cardviews": [{"name": "Ponder"}]}]}}}',
        'Talrand, Sky Summoner',
      );
      expect(views.cards, ['Ponder']);
    });

    test('a page that is not an object is refused', () {
      expect(() => parseAverageDeck('[]', 'X'), throwsFormatException);
    });
  });

  group('saving what EDHREC said', () {
    final at = DateTime.utc(2026, 12, 8, 12);
    final book = EdhrecBook.empty.adding({
      'meren-of-clan-nel-toth': EdhrecEntry(
        checkedAt: at,
        deck: parseAverageDeck(_page, 'Meren of Clan Nel Toth'),
      ),
      'unknown-commander': EdhrecEntry(checkedAt: at),
    });

    test('a book survives being saved and read back', () {
      expect(decodeEdhrecBook(encodeEdhrecBook(book)), book);
    });

    test('data from another format version is ignored', () {
      expect(decodeEdhrecBook('{"v": 99, "decks": {}}'), isNull);
      expect(decodeEdhrecBook('nope'), isNull);
    });

    test('decks are fresh for a week, missing pages for two days', () {
      final deck = book.entryFor('Meren of Clan Nel Toth')!;
      final none = book.entryFor('Unknown Commander')!;
      expect(deck.isFreshAt(at.add(const Duration(days: 6))), isTrue);
      expect(deck.isFreshAt(at.add(const Duration(days: 8))), isFalse);
      expect(none.isFreshAt(at.add(const Duration(days: 1))), isTrue);
      expect(none.isFreshAt(at.add(const Duration(days: 3))), isFalse);
      expect(
        commandersToCheck(
          ['Meren of Clan Nel Toth', 'Unknown Commander', 'Talrand'],
          book,
          at.add(const Duration(days: 3)),
        ),
        ['Unknown Commander', 'Talrand'],
      );
    });
  });
}
