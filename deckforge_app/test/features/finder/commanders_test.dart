import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/finder/domain/commander_query.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:flutter_test/flutter_test.dart';

CollectionCard _card(String name, {int copies = 1}) =>
    CollectionCard(key: name.toLowerCase(), name: name, copies: copies);

const List<CardData> _data = [
  CardData(
    name: 'Meren',
    colorIdentity: 'BG',
    typeLine: 'Legendary Creature — Human Shaman',
    canCommand: true,
  ),
  CardData(
    name: 'Kinnan',
    colorIdentity: 'UG',
    typeLine: 'Legendary Creature — Human Druid',
    canCommand: true,
  ),
  CardData(
    name: 'Atraxa',
    colorIdentity: 'WUBG',
    typeLine: 'Legendary Creature — Phyrexian Angel Horror',
    canCommand: true,
  ),
  CardData(
    name: 'Talrand',
    colorIdentity: 'U',
    typeLine: 'Legendary Creature — Merfolk Wizard',
    canCommand: true,
  ),
  CardData(
    name: 'Karn',
    typeLine: 'Legendary Creature — Construct',
    canCommand: true,
  ),
  CardData(
    name: 'Faeries',
    colorIdentity: 'U',
    typeLine: 'Legendary Creature — Faerie Rogue',
    canCommand: true,
  ),
  CardData(
    name: 'Golos',
    typeLine: 'Legendary Artifact Creature — Scout',
    canCommand: true,
    commanderLegal: false,
  ),
  CardData(name: 'Sol Ring', typeLine: 'Artifact'),
];

final Collection _collection = Collection(
  cards: {
    for (final card in [
      _card('Meren'),
      _card('Kinnan'),
      _card('Atraxa', copies: 2),
      _card('Talrand'),
      _card('Karn'),
      _card('Faeries'),
      _card('Golos'),
      _card('Sol Ring', copies: 3),
    ])
      card.key: card,
  },
  decks: const [
    ManaBoxDeck(name: 'Kinnan Deck', cards: {'kinnan': 1, 'sol ring': 1}),
    ManaBoxDeck(name: 'Superfriends', cards: {'atraxa': 1}),
  ],
);

final CardBook _book = CardBook.empty.adding(_data, const []);

void main() {
  final options = commandersIn(_collection, _book);
  List<String> names(Iterable<CommanderOption> list) => [
    for (final option in list) option.card.name,
  ];

  group('commandersIn', () {
    test('lists legal commanders only, free ones first, then A to Z', () {
      expect(names(options), [
        'Atraxa',
        'Faeries',
        'Karn',
        'Meren',
        'Talrand',
        'Kinnan',
      ]);
    });

    test('a copy in a deck is not free, but a spare copy is', () {
      final atraxa = options.firstWhere((o) => o.card.name == 'Atraxa');
      expect(atraxa.freeCopies, 1);
      expect(atraxa.decks, ['Superfriends']);
      final kinnan = options.firstWhere((o) => o.card.name == 'Kinnan');
      expect(kinnan.isFree, isFalse);
      expect(kinnan.decks, ['Kinnan Deck']);
    });

    test('cards without card data are not listed yet', () {
      expect(commandersIn(_collection, CardBook.empty), isEmpty);
    });
  });

  group('CommanderQuery', () {
    List<String> search(String text) {
      final query = CommanderQuery.parse(text);
      return names(options.where(query.matches));
    }

    test('an empty search matches everything', () {
      expect(search('  '), names(options));
    });

    test('a colour word means it has that colour', () {
      expect(search('green'), ['Atraxa', 'Meren', 'Kinnan']);
    });

    test('mono means only that colour', () {
      expect(search('mono blue'), ['Faeries', 'Talrand']);
      expect(search('monoblue'), ['Faeries', 'Talrand']);
    });

    test('guild names and letter codes mean exactly those colours', () {
      expect(search('golgari'), ['Meren']);
      expect(search('gb'), ['Meren']);
      expect(search('simic'), ['Kinnan']);
    });

    test('colourless and colour counts', () {
      expect(search('colourless'), ['Karn']);
      expect(search('colorless'), ['Karn']);
      expect(search('four colour'), ['Atraxa']);
      expect(search('2 colors'), ['Meren', 'Kinnan']);
    });

    test('other words match the name or type line, plural or not', () {
      expect(search('humans'), ['Meren', 'Kinnan']);
      expect(search('faeries'), ['Faeries']);
      expect(search('wizard'), ['Talrand']);
      expect(search('tal'), ['Talrand']);
    });

    test('every word has to match', () {
      expect(search('human green druid'), ['Kinnan']);
      expect(search('human white'), isEmpty);
    });
  });
}
