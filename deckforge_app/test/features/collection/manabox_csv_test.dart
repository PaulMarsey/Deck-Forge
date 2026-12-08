import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/domain/manabox_csv.dart';
import 'package:flutter_test/flutter_test.dart';

const _header =
    'Binder Name,Binder Type,Name,Set code,Quantity,Rarity,Language';

/// A double-faced card, written as ManaBox writes it.
final _delverRow = [
  'Bulk',
  'binder',
  'Delver of Secrets // Insectile Aberration',
  'ISD',
  '1',
  'common',
  'en',
].join(',');

Collection _parse(String csv) => switch (parseManaBox(csv)) {
  Ok(:final value) => value,
  Err(:final failure) => throw StateError('Expected a collection: $failure'),
};

void main() {
  group('parseCsv', () {
    test('handles quoted commas, doubled quotes, CRLF and a BOM', () {
      final rows = parseCsv(
        '﻿a,b\r\n"Alela, Artful Provocateur","say ""hi"""\r\n\r\nx,y',
      );
      expect(rows, [
        ['a', 'b'],
        ['Alela, Artful Provocateur', 'say "hi"'],
        ['x', 'y'],
      ]);
    });
  });

  group('parseManaBox', () {
    test('counts copies across binders and decks', () {
      final collection = _parse(
        '$_header\n'
        'Bulk,binder,Sol Ring,CMM,2,uncommon,en\n'
        'Esper Box,binder,Sol Ring,C21,1,uncommon,en\n'
        'Kinnan Deck,deck,Sol Ring,CMM,1,uncommon,en\n',
      );
      final solRing = collection.cards['sol ring']!;
      expect(solRing.copies, 4);
      expect(solRing.binders, {'Bulk': 2, 'Esper Box': 1});
      expect(collection.decks.single.name, 'Kinnan Deck');
      expect(collection.decks.single.cards, {'sol ring': 1});
      expect(collection.decksHolding('sol ring'), 1);
    });

    test('puts list cards on the wishlist, not in the collection', () {
      final collection = _parse(
        '$_header\n'
        'Bulk,binder,Counterspell,7ED,1,common,en\n'
        'Wishlist,list,Rhystic Study,PCY,1,common,en\n',
      );
      expect(collection.cards.keys, ['counterspell']);
      expect(collection.wants, {'Rhystic Study': 1});
    });

    test('keys double-faced cards by their front face', () {
      final collection = _parse(
        '$_header\n$_delverRow\n',
      );
      expect(collection.cards['delver of secrets']!.name, 'Delver of Secrets');
    });

    test('rejects a file with no Name column', () {
      expect(
        parseManaBox('Card,Count\nSol Ring,1\n'),
        isA<Err<Collection, ImportFailure>>().having(
          (e) => e.failure,
          'failure',
          ImportFailure.noNameColumn,
        ),
      );
    });

    test('rejects a file with no cards', () {
      expect(
        parseManaBox('$_header\n'),
        isA<Err<Collection, ImportFailure>>().having(
          (e) => e.failure,
          'failure',
          ImportFailure.empty,
        ),
      );
    });
  });
}
