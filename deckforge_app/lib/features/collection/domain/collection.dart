import 'package:flutter/foundation.dart';

/// One card you own, with every copy counted together.
@immutable
class CollectionCard {
  /// Creates a card entry.
  const CollectionCard({
    required this.key,
    required this.name,
    required this.copies,
    this.rarity = '',
    this.binders = const {},
    this.colorIdentity = '',
    this.typeLine = '',
  });

  /// The storage key (see `cardKey`).
  final String key;

  /// The card's name as shown, front face only.
  final String name;

  /// Every copy you own, including copies in decks.
  final int copies;

  /// Rarity in lower case, or empty when unknown.
  final String rarity;

  /// Copies per binder name, for cards kept in binders.
  final Map<String, int> binders;

  /// Colour identity letters in WUBRG order, or empty when unknown.
  final String colorIdentity;

  /// The type line, or empty when unknown.
  final String typeLine;

  /// A copy with the given fields replaced.
  CollectionCard copyWith({
    int? copies,
    String? rarity,
    Map<String, int>? binders,
    String? colorIdentity,
    String? typeLine,
  }) {
    return CollectionCard(
      key: key,
      name: name,
      copies: copies ?? this.copies,
      rarity: rarity ?? this.rarity,
      binders: binders ?? this.binders,
      colorIdentity: colorIdentity ?? this.colorIdentity,
      typeLine: typeLine ?? this.typeLine,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CollectionCard &&
      other.key == key &&
      other.name == name &&
      other.copies == copies &&
      other.rarity == rarity &&
      mapEquals(other.binders, binders) &&
      other.colorIdentity == colorIdentity &&
      other.typeLine == typeLine;

  @override
  int get hashCode => Object.hash(
    key,
    name,
    copies,
    rarity,
    Object.hashAllUnordered(binders.entries.map((e) => '${e.key}=${e.value}')),
    colorIdentity,
    typeLine,
  );
}

/// A deck you built in ManaBox: card keys to copies.
@immutable
class ManaBoxDeck {
  /// Creates a deck.
  const ManaBoxDeck({required this.name, required this.cards});

  /// The deck's name in ManaBox.
  final String name;

  /// Card keys to copies.
  final Map<String, int> cards;

  /// How many cards the deck holds.
  int get size => cards.values.fold(0, (sum, n) => sum + n);

  @override
  bool operator ==(Object other) =>
      other is ManaBoxDeck &&
      other.name == name &&
      mapEquals(other.cards, cards);

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAllUnordered(cards.entries.map((e) => '${e.key}=${e.value}')),
  );
}

/// Everything you own: cards, ManaBox decks and wanted cards.
@immutable
class Collection {
  /// Creates a collection.
  const Collection({
    this.cards = const {},
    this.decks = const [],
    this.wants = const {},
  });

  /// An empty collection.
  static const Collection empty = Collection();

  /// Cards by key.
  final Map<String, CollectionCard> cards;

  /// ManaBox decks, in the order they were imported.
  final List<ManaBoxDeck> decks;

  /// Wanted card names to copies, from ManaBox lists.
  final Map<String, int> wants;

  /// Whether nothing has been imported.
  bool get isEmpty => cards.isEmpty;

  /// Distinct cards.
  int get uniqueCount => cards.length;

  /// Every copy of every card.
  int get copyCount => cards.values.fold(0, (sum, c) => sum + c.copies);

  /// Decks that hold the card with [key].
  int decksHolding(String key) =>
      decks.where((d) => d.cards.containsKey(key)).length;

  @override
  bool operator ==(Object other) =>
      other is Collection &&
      mapEquals(other.cards, cards) &&
      listEquals(other.decks, decks) &&
      mapEquals(other.wants, wants);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(cards.values),
    Object.hashAll(decks),
    Object.hashAllUnordered(wants.entries.map((e) => '${e.key}=${e.value}')),
  );
}

/// Why an import didn't produce a collection.
enum ImportFailure {
  /// The CSV has no Name column, so it isn't a ManaBox export.
  noNameColumn,

  /// The file has no card rows.
  empty,

  /// The file couldn't be read as text.
  unreadable,

  /// The saved website data isn't in the shape Deckforge wrote.
  badLegacyData,

  /// There was no saved website data to copy.
  noLegacyData,

  /// The person closed the file picker without choosing a file.
  cancelled,

  /// The device refused to save the collection, usually because it's full.
  storageFull,
}
