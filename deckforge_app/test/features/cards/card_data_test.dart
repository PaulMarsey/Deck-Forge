import 'package:deckforge/features/cards/data/card_book_codec.dart';
import 'package:deckforge/features/cards/data/scryfall_client.dart';
import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:flutter_test/flutter_test.dart';

/// A trimmed copy of what Scryfall's `/cards/collection` returns.
const String _scryfallAnswer = '''
{
  "object": "list",
  "not_found": [{"name": "Not A Real Card"}],
  "data": [
    {
      "name": "Alela, Artful Provocateur",
      "type_line": "Legendary Creature — Faerie Warlock",
      "oracle_text": "Flying, deathtouch, lifelink",
      "color_identity": ["B", "U", "W"],
      "cmc": 4.0,
      "mana_cost": "{1}{W}{U}{B}",
      "legalities": {"commander": "legal"},
      "image_uris": {
        "normal": "https://img/alela.jpg",
        "art_crop": "https://img/alela-art.jpg"
      },
      "artist": "Grace Painter",
      "prices": {"eur": "3.10"},
      "scryfall_uri": "https://scryfall.com/card/eld/189"
    },
    {
      "name": "Grist, the Hunger Tide",
      "type_line": "Legendary Planeswalker — Grist",
      "oracle_text": "Grist, the Hunger Tide can be your commander.",
      "color_identity": ["G", "B"],
      "cmc": 3,
      "legalities": {"commander": "legal"}
    },
    {
      "name": "Delver of Secrets // Insectile Aberration",
      "type_line": "Creature — Human Wizard // Creature — Human Insect",
      "color_identity": ["U"],
      "cmc": 1,
      "card_faces": [
        {
          "name": "Delver of Secrets",
          "mana_cost": "{U}",
          "oracle_text": "Look at the top card of your library."
        },
        {"name": "Insectile Aberration", "oracle_text": "Flying"}
      ],
      "legalities": {"commander": "legal"},
      "prices": {"eur": null, "eur_foil": "0.40"}
    },
    {
      "name": "Golos, Tireless Pilgrim",
      "type_line": "Legendary Artifact Creature — Scout",
      "color_identity": [],
      "cmc": 5,
      "legalities": {"commander": "banned"}
    }
  ]
}
''';

void main() {
  final batch = parseScryfallCollection(_scryfallAnswer);
  CardData named(String name) =>
      batch.found.firstWhere((card) => card.name == name);

  group('reading Scryfall', () {
    test('finds every card and the names it did not know', () {
      expect(batch.found, hasLength(4));
      expect(batch.notFound, ['Not A Real Card']);
    });

    test('a legendary creature can command, with its picture and text', () {
      final alela = named('Alela, Artful Provocateur');
      expect(alela.canCommand, isTrue);
      expect(alela.commanderLegal, isTrue);
      expect(alela.colorIdentity, 'WUB');
      expect(alela.manaValue, 4);
      expect(alela.oracleText, 'Flying, deathtouch, lifelink');
      expect(alela.artUrl, 'https://img/alela-art.jpg');
      expect(alela.artist, 'Grace Painter');
      expect(alela.priceEur, '3.10');
    });

    test('a card that says it can be your commander can', () {
      final grist = named('Grist, the Hunger Tide');
      expect(grist.canCommand, isTrue);
      expect(grist.colorIdentity, 'BG');
    });

    test('a double-faced card goes under its front face, without text', () {
      final delver = named('Delver of Secrets');
      expect(delver.key, 'delver of secrets');
      expect(delver.canCommand, isFalse);
      expect(delver.oracleText, isEmpty);
      expect(delver.manaCost, '{U}');
      expect(delver.priceEur, '0.40');
    });

    test('a Commander ban makes a commander illegal', () {
      final golos = named('Golos, Tireless Pilgrim');
      expect(golos.canCommand, isTrue);
      expect(golos.commanderLegal, isFalse);
      expect(golos.colorIdentity, isEmpty);
    });

    test('an answer that is not a card list is refused', () {
      expect(() => parseScryfallCollection('[1, 2]'), throwsFormatException);
    });
  });

  group('saving card data', () {
    test('a card book survives being saved and read back', () {
      final book = CardBook.empty.adding(batch.found, const ['not a card']);
      expect(decodeCardBook(encodeCardBook(book)), book);
    });

    test('data from another format version is ignored', () {
      expect(decodeCardBook('{"v": 999, "cards": {}}'), isNull);
      expect(decodeCardBook('not json'), isNull);
      expect(decodeCardBook(null), isNull);
    });

    test('a card that turns up stops being unknown', () {
      final book = CardBook.empty.adding(const [], const ['sol ring']).adding(
        const [CardData(name: 'Sol Ring')],
        const [],
      );
      expect(book.unknown, isEmpty);
      expect(book.hasLookedUp('sol ring'), isTrue);
    });
  });

  test('colour letters come back in WUBRG order', () {
    expect(wubrg(['g', 'W', 'B', 'x']), 'WBG');
  });
}
