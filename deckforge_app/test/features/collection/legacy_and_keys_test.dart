import 'dart:convert';

import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/data/collection_codec.dart';
import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/domain/legacy_deckforge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cardKey', () {
    test('matches the website: front face, no accents, lower case', () {
      expect(cardKey("Lim-Dûl's Vault"), "lim-dul's vault");
      expect(cardKey('Jötun Grunt'), 'jotun grunt');
      expect(cardKey('Fire // Ice'), 'fire');
      expect(cardKey('  Sol Ring '), 'sol ring');
    });
  });

  group('parseLegacyDeckforge', () {
    test('reads the website collection, decks, wishlist and card data', () {
      final saved = jsonEncode({
        'col': {
          'sol ring': {
            'n': 'Sol Ring',
            'q': 3,
            'r': 'uncommon',
            'b': {'Bulk': 2},
          },
          'counterspell': {'n': 'Counterspell', 'q': 1},
        },
        'decks': [
          {
            'id': 1,
            'name': 'Kinnan',
            'cards': {'sol ring': 1},
            'mb': 1,
          },
        ],
        'meta': {
          'sol ring': {'n': 'Sol Ring', 'ci': '', 't': 'Artifact'},
          'counterspell': {'n': 'Counterspell', 'ci': 'U', 't': 'Instant'},
        },
        'wish': {
          'rhystic study': {'n': 'Rhystic Study', 'q': 1},
        },
      });
      final result = parseLegacyDeckforge(saved);
      final collection = switch (result) {
        Ok(:final value) => value,
        Err() => throw StateError('Expected a collection'),
      };
      expect(collection.cards['sol ring']!.copies, 3);
      expect(collection.cards['sol ring']!.binders, {'Bulk': 2});
      expect(collection.cards['counterspell']!.colorIdentity, 'U');
      expect(collection.cards['counterspell']!.typeLine, 'Instant');
      expect(collection.decks.single.name, 'Kinnan');
      expect(collection.wants, {'Rhystic Study': 1});
    });

    test('reports missing and broken data distinctly', () {
      expect(
        parseLegacyDeckforge(null),
        isA<Err<Collection, ImportFailure>>().having(
          (e) => e.failure,
          'failure',
          ImportFailure.noLegacyData,
        ),
      );
      expect(
        parseLegacyDeckforge('{not json'),
        isA<Err<Collection, ImportFailure>>().having(
          (e) => e.failure,
          'failure',
          ImportFailure.badLegacyData,
        ),
      );
    });
  });

  group('collection codec', () {
    test('round-trips a collection', () {
      const collection = Collection(
        cards: {
          'sol ring': CollectionCard(
            key: 'sol ring',
            name: 'Sol Ring',
            copies: 2,
            rarity: 'uncommon',
            binders: {'Bulk': 2},
            typeLine: 'Artifact',
          ),
        },
        decks: [
          ManaBoxDeck(name: 'Kinnan', cards: {'sol ring': 1}),
        ],
        wants: {'Rhystic Study': 1},
      );
      expect(decodeCollection(encodeCollection(collection)), collection);
    });

    test('ignores text it cannot read', () {
      expect(decodeCollection(null), isNull);
      expect(decodeCollection('{"v": 99}'), isNull);
      expect(decodeCollection('nope'), isNull);
    });
  });
}
