import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/edhrec/data/edhrec_client.dart';
import 'package:deckforge/features/edhrec/data/edhrec_repository.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';

/// Made-up average decks for the sample collection's commanders, so
/// `?demo=1` and the tests can rank commanders without a network. They mix
/// sample cards with cards the sample doesn't own; they aren't EDHREC's.
const Map<String, AverageDeck> sampleAverageDecks = {
  'alela-artful-provocateur': AverageDeck(
    cards: [
      'Bitterblossom',
      'Spellstutter Sprite',
      'Faerie Mastermind',
      'Sigil of the Empty Throne',
      'Sol Ring',
      'Arcane Signet',
      'Swords to Plowshares',
      'Counterspell',
      'Watery Grave',
      'Rhystic Study',
      'Smothering Tithe',
      'Esper Sentinel',
    ],
  ),
  'atraxa-praetors-voice': AverageDeck(
    cards: [
      'Sol Ring',
      'Arcane Signet',
      'Swords to Plowshares',
      'Counterspell',
      'Watery Grave',
      'Doubling Season',
      'Deepglow Skate',
      'Evolution Sage',
      'Inexorable Tide',
      'Contagion Engine',
    ],
  ),
  'meren-of-clan-nel-toth': AverageDeck(
    cards: [
      'Sol Ring',
      'Arcane Signet',
      'Sakura-Tribe Elder',
      'Viscera Seer',
      'Spore Frog',
      'Eternal Witness',
      'Skullclamp',
      "Ashnod's Altar",
    ],
  ),
  'talrand-sky-summoner': AverageDeck(
    cards: [
      'Counterspell',
      'Sol Ring',
      'Arcane Signet',
      "Lim-Dûl's Vault",
      'Rhystic Study',
      'Brainstorm',
      'Ponder',
      'Preordain',
      'Opt',
    ],
  ),
  'kinnan-bonder-prodigy': AverageDeck(
    cards: [
      'Basalt Monolith',
      'Sol Ring',
      'Arcane Signet',
      'Counterspell',
      'Birds of Paradise',
      'Llanowar Elves',
      'Freed from the Real',
    ],
  ),
};

/// A stand-in for EDHREC that answers from [sampleAverageDecks] and has no
/// page for anything else.
class SampleEdhrecClient implements EdhrecClient {
  /// Creates the stand-in.
  const SampleEdhrecClient();

  @override
  Future<Result<AverageDeck?, EdhrecFailure>> averageDeck(
    String commander,
  ) async => Ok(sampleAverageDecks[edhrecSlug(commander)]);
}

/// An EDHREC store that keeps its text in memory and never saves it.
class MemoryEdhrecStore implements EdhrecStore {
  /// Creates an empty store.
  MemoryEdhrecStore();

  String? _text;

  @override
  String? read() => _text;

  @override
  Future<bool> write(String text) async {
    _text = text;
    return true;
  }
}
