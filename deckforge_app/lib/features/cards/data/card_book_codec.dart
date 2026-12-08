import 'dart:convert';

import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';

/// The saved card book's format version. Raising it makes every device look
/// its cards up again, for when card data gains fields.
const int cardBookVersion = 1;

/// [book] as text to save.
String encodeCardBook(CardBook book) => jsonEncode({
  'v': cardBookVersion,
  'cards': {
    for (final MapEntry(:key, :value) in book.cards.entries)
      key: value.toJson(),
  },
  'unknown': book.unknown.toList()..sort(),
});

/// The card book saved in [text], or null if there isn't one in this
/// version's format.
CardBook? decodeCardBook(String? text) {
  if (text == null || text.isEmpty) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, Object?> || decoded['v'] != cardBookVersion) {
    return null;
  }
  final cards = decoded['cards'];
  final unknown = decoded['unknown'];
  return CardBook(
    cards: Map.unmodifiable({
      if (cards is Map<String, Object?>)
        for (final MapEntry(:key, :value) in cards.entries)
          if (cardDataFromJson(value) case final card?) key: card,
    }),
    unknown: Set.unmodifiable({
      if (unknown is List<Object?>) ...unknown.whereType<String>(),
    }),
  );
}
