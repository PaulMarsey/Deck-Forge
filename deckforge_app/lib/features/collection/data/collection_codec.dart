import 'dart:convert';

import 'package:deckforge/features/collection/domain/collection.dart';

/// The version written alongside saved collections, bumped on any change to
/// the saved shape.
const int collectionFormatVersion = 1;

/// Turns [collection] into the JSON text that gets saved.
String encodeCollection(Collection collection) => jsonEncode({
  'v': collectionFormatVersion,
  'cards': [
    for (final c in collection.cards.values)
      {
        'k': c.key,
        'n': c.name,
        'q': c.copies,
        if (c.rarity.isNotEmpty) 'r': c.rarity,
        if (c.binders.isNotEmpty) 'b': c.binders,
        if (c.colorIdentity.isNotEmpty) 'ci': c.colorIdentity,
        if (c.typeLine.isNotEmpty) 't': c.typeLine,
      },
  ],
  'decks': [
    for (final d in collection.decks) {'name': d.name, 'cards': d.cards},
  ],
  'wants': collection.wants,
});

/// Reads saved JSON text back into a collection.
///
/// Returns null when the text isn't a collection this version can read, so
/// the caller can fall back to an empty collection on purpose.
Collection? decodeCollection(String? saved) {
  if (saved == null) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(saved);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, Object?> ||
      decoded['v'] != collectionFormatVersion) {
    return null;
  }
  final cards = <String, CollectionCard>{};
  for (final raw in _list(decoded['cards'])) {
    if (raw is! Map<String, Object?>) continue;
    final key = raw['k'];
    final name = raw['n'];
    final copies = raw['q'];
    if (key is! String || name is! String || copies is! int) continue;
    cards[key] = CollectionCard(
      key: key,
      name: name,
      copies: copies,
      rarity: _string(raw['r']),
      binders: _counts(raw['b']),
      colorIdentity: _string(raw['ci']),
      typeLine: _string(raw['t']),
    );
  }
  return Collection(
    cards: Map.unmodifiable(cards),
    decks: List.unmodifiable([
      for (final raw in _list(decoded['decks']))
        if (raw is Map<String, Object?> && raw['name'] is String)
          ManaBoxDeck(
            name: raw['name']! as String,
            cards: Map.unmodifiable(_counts(raw['cards'])),
          ),
    ]),
    wants: Map.unmodifiable(_counts(decoded['wants'])),
  );
}

List<Object?> _list(Object? raw) => raw is List<Object?> ? raw : const [];

String _string(Object? raw) => raw is String ? raw : '';

Map<String, int> _counts(Object? raw) {
  if (raw is! Map<String, Object?>) return const {};
  return {
    for (final e in raw.entries)
      if (e.value is int) e.key: e.value! as int,
  };
}
