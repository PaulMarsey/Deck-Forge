import 'dart:convert';

import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:deckforge/features/collection/domain/collection.dart';

/// Reads the data the Deckforge website saved in the browser.
///
/// The website stores one JSON object: `col` (key to `{n, q, r, b}`),
/// `decks` (a list of `{name, cards}`), `meta` (card data from Scryfall,
/// of which the colour identity `ci` and type line `t` are kept) and `wish`.
Result<Collection, ImportFailure> parseLegacyDeckforge(String? saved) {
  if (saved == null || saved.trim().isEmpty) {
    return const Err(ImportFailure.noLegacyData);
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(saved);
  } on FormatException {
    return const Err(ImportFailure.badLegacyData);
  }
  if (decoded is! Map<String, Object?>) {
    return const Err(ImportFailure.badLegacyData);
  }
  final col = decoded['col'];
  if (col is! Map<String, Object?>) {
    return const Err(ImportFailure.badLegacyData);
  }
  final meta = decoded['meta'];
  final cards = <String, CollectionCard>{};
  for (final entry in col.entries) {
    final card = _card(entry.key, entry.value, meta);
    if (card != null) cards[card.key] = card;
  }
  if (cards.isEmpty) return const Err(ImportFailure.empty);
  return Ok(
    Collection(
      cards: Map.unmodifiable(cards),
      decks: List.unmodifiable(_decks(decoded['decks'])),
      wants: Map.unmodifiable(_wants(decoded['wish'])),
    ),
  );
}

CollectionCard? _card(String key, Object? raw, Object? meta) {
  if (raw is! Map<String, Object?>) return null;
  final name = raw['n'];
  if (name is! String || name.trim().isEmpty) return null;
  final info = meta is Map<String, Object?> ? meta[key] : null;
  final binders = raw['b'];
  return CollectionCard(
    key: cardKey(key),
    name: frontFace(name),
    copies: _int(raw['q'], fallback: 1),
    rarity: raw['r'] is String ? raw['r']! as String : '',
    binders: binders is Map<String, Object?>
        ? {for (final b in binders.entries) b.key: _int(b.value, fallback: 0)}
        : const {},
    colorIdentity: info is Map<String, Object?> && info['ci'] is String
        ? info['ci']! as String
        : '',
    typeLine: info is Map<String, Object?> && info['t'] is String
        ? info['t']! as String
        : '',
  );
}

List<ManaBoxDeck> _decks(Object? raw) {
  if (raw is! List<Object?>) return const [];
  final decks = <ManaBoxDeck>[];
  for (final item in raw) {
    if (item is! Map<String, Object?>) continue;
    final name = item['name'];
    final cards = item['cards'];
    if (name is! String || cards is! Map<String, Object?>) continue;
    decks.add(
      ManaBoxDeck(
        name: name,
        cards: Map.unmodifiable({
          for (final c in cards.entries) c.key: _int(c.value, fallback: 1),
        }),
      ),
    );
  }
  return decks;
}

Map<String, int> _wants(Object? raw) {
  if (raw is! Map<String, Object?>) return const {};
  final wants = <String, int>{};
  for (final entry in raw.entries) {
    final value = entry.value;
    if (value is Map<String, Object?> && value['n'] is String) {
      wants[value['n']! as String] = _int(value['q'], fallback: 1);
    }
  }
  return wants;
}

int _int(Object? value, {required int fallback}) => switch (value) {
  final int n => n,
  final double n => n.round(),
  final String s => int.tryParse(s) ?? fallback,
  _ => fallback,
};
