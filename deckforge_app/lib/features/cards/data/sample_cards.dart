import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/cards/data/card_data_repository.dart';
import 'package:deckforge/features/cards/data/scryfall_client.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:deckforge/features/collection/domain/card_key.dart';

/// Card data for the sample collection, so `?demo=1` works offline.
const List<CardData> sampleCards = [
  CardData(
    name: 'Alela, Artful Provocateur',
    colorIdentity: 'WUB',
    typeLine: 'Legendary Creature — Faerie Warlock',
    manaValue: 4,
    manaCost: '{1}{W}{U}{B}',
    canCommand: true,
    oracleText:
        'Flying, deathtouch, lifelink\n'
        'Other creatures you control with flying get +1/+0.\n'
        'Whenever you cast an artifact or enchantment spell, create a 1/1 '
        'blue Faerie creature token with flying.',
  ),
  CardData(
    name: "Atraxa, Praetors' Voice",
    colorIdentity: 'WUBG',
    typeLine: 'Legendary Creature — Phyrexian Angel Horror',
    manaValue: 4,
    manaCost: '{G}{W}{U}{B}',
    canCommand: true,
    oracleText:
        'Flying, vigilance, deathtouch, lifelink\n'
        'At the beginning of your end step, proliferate.',
  ),
  CardData(
    name: 'Kinnan, Bonder Prodigy',
    colorIdentity: 'UG',
    typeLine: 'Legendary Creature — Human Druid',
    manaValue: 2,
    manaCost: '{G}{U}',
    canCommand: true,
    oracleText:
        'Whenever you tap a nonland permanent for mana, add one additional '
        'mana of any type that permanent produced.\n'
        '{5}{G}{U}: Look at the top five cards of your library. You may put '
        'a non-Human creature card from among them onto the battlefield. Put '
        'the rest on the bottom of your library in a random order.',
  ),
  CardData(
    name: 'Meren of Clan Nel Toth',
    colorIdentity: 'BG',
    typeLine: 'Legendary Creature — Human Shaman',
    manaValue: 4,
    manaCost: '{2}{B}{G}',
    canCommand: true,
    oracleText:
        'Whenever another creature you control dies, you get an experience '
        'counter.\n'
        'At the beginning of your end step, choose target creature card in '
        "your graveyard. If that card's mana value is less than or equal to "
        'the number of experience counters you have, return it to the '
        'battlefield. Otherwise, put it into your hand.',
  ),
  CardData(
    name: 'Talrand, Sky Summoner',
    colorIdentity: 'U',
    typeLine: 'Legendary Creature — Merfolk Wizard',
    manaValue: 4,
    manaCost: '{2}{U}{U}',
    canCommand: true,
    oracleText:
        'Whenever you cast an instant or sorcery spell, create a 2/2 blue '
        'Drake creature token with flying.',
  ),
  CardData(
    name: 'Bitterblossom',
    colorIdentity: 'B',
    typeLine: 'Kindred Enchantment — Faerie',
  ),
  CardData(
    name: 'Spellstutter Sprite',
    colorIdentity: 'U',
    typeLine: 'Creature — Faerie Wizard',
  ),
  CardData(
    name: 'Faerie Mastermind',
    colorIdentity: 'U',
    typeLine: 'Creature — Faerie Rogue',
  ),
  CardData(
    name: 'Sigil of the Empty Throne',
    colorIdentity: 'W',
    typeLine: 'Enchantment',
  ),
  CardData(name: 'Sol Ring', typeLine: 'Artifact'),
  CardData(name: 'Arcane Signet', typeLine: 'Artifact'),
  CardData(name: 'Basalt Monolith', typeLine: 'Artifact'),
  CardData(
    name: 'Swords to Plowshares',
    colorIdentity: 'W',
    typeLine: 'Instant',
  ),
  CardData(name: 'Counterspell', colorIdentity: 'U', typeLine: 'Instant'),
  CardData(
    name: 'Watery Grave',
    colorIdentity: 'UB',
    typeLine: 'Land — Island Swamp',
  ),
  CardData(
    name: "Lim-Dûl's Vault",
    colorIdentity: 'UB',
    typeLine: 'Instant',
  ),
];

/// A stand-in for Scryfall that answers from [sampleCards] and knows no
/// other card. Used for `?demo=1` and in tests, so neither needs a network.
class SampleScryfallClient implements ScryfallClient {
  /// Creates the stand-in.
  const SampleScryfallClient();

  @override
  Future<Result<ScryfallBatch, LookupFailure>> lookUp(
    List<String> names,
  ) async {
    final byKey = {for (final card in sampleCards) card.key: card};
    final found = [
      for (final name in names) ?byKey[cardKey(name)],
    ];
    return Ok(
      ScryfallBatch(
        found: found,
        notFound: [
          for (final name in names)
            if (!byKey.containsKey(cardKey(name))) name,
        ],
      ),
    );
  }
}

/// A card data store that keeps its text in memory and never saves it.
class MemoryCardDataStore implements CardDataStore {
  /// Creates an empty store.
  MemoryCardDataStore();

  String? _text;

  @override
  String? read() => _text;

  @override
  Future<bool> write(String text) async {
    _text = text;
    return true;
  }
}
