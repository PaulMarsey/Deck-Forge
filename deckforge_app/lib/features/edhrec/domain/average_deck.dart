import 'dart:convert';

import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:flutter/foundation.dart';

/// An archetype EDHREC sorts a commander's decks into, such as Reanimator.
@immutable
class EdhrecTheme {
  /// Creates a theme.
  const EdhrecTheme({required this.name, required this.slug});

  /// Its name, such as "Reanimator".
  final String name;

  /// Its part of EDHREC's addresses, such as "reanimator".
  final String slug;

  @override
  bool operator ==(Object other) =>
      other is EdhrecTheme && other.name == name && other.slug == slug;

  @override
  int get hashCode => Object.hash(name, slug);
}

/// EDHREC's average deck for a commander: the cards most decks for it play.
@immutable
class AverageDeck {
  /// Creates an average deck.
  const AverageDeck({
    required this.cards,
    this.deckCount = 0,
    this.themes = const [],
  });

  /// The cards' names, front face only, without the commander or basic
  /// lands.
  final List<String> cards;

  /// How many decks EDHREC built the average from.
  final int deckCount;

  /// The commander's most common archetypes, most common first.
  final List<EdhrecTheme> themes;

  /// The deck as saved on the device.
  Map<String, Object?> toJson() => {
    'c': cards,
    if (deckCount > 0) 'n': deckCount,
    if (themes.isNotEmpty)
      'th': [
        for (final theme in themes) [theme.name, theme.slug],
      ],
  };

  @override
  bool operator ==(Object other) =>
      other is AverageDeck &&
      listEquals(other.cards, cards) &&
      other.deckCount == deckCount &&
      listEquals(other.themes, themes);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(cards), deckCount, Object.hashAll(themes));
}

/// A commander's name as EDHREC writes it in addresses, the same way the
/// website works it out: front face, no accents, lower case, letters,
/// digits and hyphens only.
String edhrecSlug(String name) =>
    plainLower(frontFace(name))
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp('-+'), '-');

/// Reads EDHREC's average-deck page for [commander].
///
/// EDHREC has written the list a few different ways over time, so every
/// shape the website copes with is read here too. Throws a
/// [FormatException] if [body] isn't a JSON object.
AverageDeck parseAverageDeck(String body, String commander) {
  final Object? decoded = jsonDecode(body);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Not an EDHREC page');
  }
  final names = <String, String>{};
  void add(Object? name) {
    if (name is! String || name.trim().isEmpty) return;
    final front = frontFace(name);
    names.putIfAbsent(cardKey(front), () => front);
  }

  void addEntry(Object? entry) {
    if (entry is List<Object?> && entry.isNotEmpty) {
      add(entry.first);
    } else if (entry is String) {
      final counted = _countedLine.firstMatch(entry);
      add(counted == null ? entry : counted[2]);
    } else if (entry is Map<String, Object?>) {
      add(entry['name']);
    }
  }

  final deck = decoded['deck'];
  final cards = deck is Map<String, Object?> ? deck['cards'] : null;
  if (deck is List<Object?>) {
    deck.forEach(addEntry);
  } else if (cards is List<Object?>) {
    cards.forEach(addEntry);
  } else if (cards is Map<String, Object?>) {
    for (final group in cards.values) {
      if (group is List<Object?>) {
        group.forEach(addEntry);
      } else if (group is Map<String, Object?>) {
        group.keys.forEach(add);
      }
    }
  }
  final page = _path(decoded, ['container', 'json_dict']);
  if (names.isEmpty && page != null) {
    final lists = page['cardlists'];
    if (lists is List<Object?>) {
      for (final list in lists.whereType<Map<String, Object?>>()) {
        final views = list['cardviews'];
        if (views is List<Object?>) {
          for (final view in views.whereType<Map<String, Object?>>()) {
            add(view['name']);
          }
        }
      }
    }
  }
  names
    ..remove(cardKey(commander))
    ..removeWhere((key, _) => basicLandKeys.contains(key));
  final card = page == null ? null : _path(page, ['card']);
  final taglinks = _path(decoded, ['panels'])?['taglinks'];
  return AverageDeck(
    cards: List.unmodifiable(names.values),
    deckCount: _int(card?['num_decks']) ?? _int(decoded['num_decks']) ?? 0,
    themes: List.unmodifiable(
      [
        if (taglinks is List<Object?>)
          for (final link in taglinks.whereType<Map<String, Object?>>())
            if ((link['value'], link['slug']) case (
              final String name,
              final String slug,
            ))
              EdhrecTheme(name: name, slug: slug),
      ].take(5),
    ),
  );
}

/// Reads an average deck saved by [AverageDeck.toJson], or null if [json]
/// isn't one.
AverageDeck? averageDeckFromJson(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final cards = json['c'];
  final themes = json['th'];
  if (cards is! List<Object?>) return null;
  return AverageDeck(
    cards: List.unmodifiable(cards.whereType<String>()),
    deckCount: _int(json['n']) ?? 0,
    themes: List.unmodifiable([
      if (themes is List<Object?>)
        for (final theme in themes)
          if (theme case [final String name, final String slug])
            EdhrecTheme(name: name, slug: slug),
    ]),
  );
}

final RegExp _countedLine = RegExp(r'^(\d+)x?\s+(.+)$');

Map<String, Object?>? _path(Map<String, Object?> from, List<String> keys) {
  Object? at = from;
  for (final key in keys) {
    if (at is! Map<String, Object?>) return null;
    at = at[key];
  }
  return at is Map<String, Object?> ? at : null;
}

int? _int(Object? value) => switch (value) {
  final int n => n,
  final double n => n.round(),
  final String s => int.tryParse(s),
  _ => null,
};
