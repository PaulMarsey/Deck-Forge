import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/data/collection_codec.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/domain/manabox_csv.dart';

/// A small ManaBox export used to preview the app with `?demo=1`.
const String sampleManaBoxCsv = '''
Binder Name,Binder Type,Name,Quantity,Rarity
Esper Box,binder,"Alela, Artful Provocateur",1,mythic
Esper Box,binder,"Atraxa, Praetors' Voice",1,mythic
Esper Box,binder,Bitterblossom,1,mythic
Esper Box,binder,Spellstutter Sprite,2,common
Esper Box,binder,Faerie Mastermind,1,rare
Esper Box,binder,Sigil of the Empty Throne,1,rare
Bulk,binder,Sol Ring,3,uncommon
Bulk,binder,Arcane Signet,2,common
Bulk,binder,Swords to Plowshares,2,uncommon
Bulk,binder,Counterspell,4,common
Bulk,binder,Watery Grave,1,rare
Bulk,binder,Lim-Dûl's Vault,1,uncommon
Bulk,binder,"Talrand, Sky Summoner",1,rare
Bulk,binder,Meren of Clan Nel Toth,1,mythic
Kinnan Deck,deck,"Kinnan, Bonder Prodigy",1,mythic
Kinnan Deck,deck,Basalt Monolith,1,uncommon
Kinnan Deck,deck,Sol Ring,1,uncommon
Wishlist,list,Rhystic Study,1,common
''';

/// A collection store that keeps its text in memory and never saves it.
class MemoryCollectionStore implements CollectionStore {
  /// Creates a store holding the given text, or nothing.
  MemoryCollectionStore([this._text]);

  /// A store holding the sample collection.
  factory MemoryCollectionStore.sample() {
    final parsed = parseManaBox(sampleManaBoxCsv);
    return MemoryCollectionStore(switch (parsed) {
      Ok(:final value) => encodeCollection(value),
      Err() => null,
    });
  }

  String? _text;

  @override
  String? read() => _text;

  @override
  Future<bool> write(String text) async {
    _text = text;
    return true;
  }
}
