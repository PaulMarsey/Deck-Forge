import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/cards/data/card_data_repository.dart';
import 'package:deckforge/features/cards/data/sample_cards.dart';
import 'package:deckforge/features/cards/data/scryfall_client.dart';
import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Scryfall stand-in that knows every card, records each batch, and can
/// be told to fail.
class _FakeScryfall implements ScryfallClient {
  _FakeScryfall({this.failWith});

  final LookupFailure? failWith;
  final List<List<String>> batches = [];

  @override
  Future<Result<ScryfallBatch, LookupFailure>> lookUp(
    List<String> names,
  ) async {
    batches.add(names);
    final failure = failWith;
    if (failure != null) return Err(failure);
    return Ok(
      ScryfallBatch(
        found: [
          for (final name in names)
            if (!name.startsWith('Unknown')) CardData(name: name),
        ],
        notFound: const [],
      ),
    );
  }
}

/// A store that can be told to refuse writes.
class _FakeStore implements CardDataStore {
  _FakeStore({this.refuse = false});

  final bool refuse;
  String? saved;

  @override
  String? read() => saved;

  @override
  Future<bool> write(String text) async {
    if (refuse) return false;
    saved = text;
    return true;
  }
}

List<String> _names(int count) => [
  for (var i = 0; i < count; i++) 'Card ${i.toString().padLeft(3, '0')}',
];

void main() {
  test('asks about 75 names at a time and saves before publishing', () async {
    final scryfall = _FakeScryfall();
    final store = _FakeStore();
    final repository = CardDataRepository(store, scryfall);
    addTearDown(repository.dispose);
    final published = <CardBook>[];
    final subscription = repository.watch().listen(published.add);
    addTearDown(subscription.cancel);
    final progress = <int>[];

    final result = await repository.lookUp(
      _names(160),
      onProgress: (done, total) => progress.add(done),
    );
    await Future<void>.delayed(Duration.zero);

    expect(result, isA<Ok<int, LookupFailure>>());
    expect([for (final b in scryfall.batches) b.length], [75, 75, 10]);
    expect(progress, [0, 75, 150, 160]);
    expect(published.last.cards, hasLength(160));
    expect(CardDataRepository(store, scryfall).current, repository.current);
  });

  test('names Scryfall does not answer for are not asked again', () async {
    final repository = CardDataRepository(_FakeStore(), _FakeScryfall());
    addTearDown(repository.dispose);

    await repository.lookUp(['Unknown Card', 'Sol Ring']);

    expect(repository.current.unknown, {'unknown card'});
    expect(repository.current.hasLookedUp('unknown card'), isTrue);
    expect(repository.current.cards.keys, ['sol ring']);
  });

  test('stops between batches when asked', () async {
    final scryfall = _FakeScryfall();
    final repository = CardDataRepository(_FakeStore(), scryfall);
    addTearDown(repository.dispose);

    await repository.lookUp(
      _names(200),
      shouldStop: () => scryfall.batches.isNotEmpty,
    );

    expect(scryfall.batches, hasLength(1));
    expect(repository.current.cards, hasLength(75));
  });

  test('a failed batch keeps what came before and says why', () async {
    final repository = CardDataRepository(
      _FakeStore(),
      _FakeScryfall(failWith: LookupFailure.offline),
    );
    addTearDown(repository.dispose);

    final result = await repository.lookUp(_names(3));

    expect(
      result,
      isA<Err<int, LookupFailure>>().having(
        (e) => e.failure,
        'failure',
        LookupFailure.offline,
      ),
    );
    expect(repository.current, CardBook.empty);
  });

  test('publishes nothing when the device refuses to save', () async {
    final repository = CardDataRepository(
      _FakeStore(refuse: true),
      _FakeScryfall(),
    );
    addTearDown(repository.dispose);

    final result = await repository.lookUp(_names(3));

    expect(
      result,
      isA<Err<int, LookupFailure>>().having(
        (e) => e.failure,
        'failure',
        LookupFailure.storageFull,
      ),
    );
    expect(repository.current, CardBook.empty);
  });

  test('looks up rares first and skips basic lands and known cards', () {
    const collection = Collection(
      cards: {
        'forest': CollectionCard(key: 'forest', name: 'Forest', copies: 9),
        'sol ring': CollectionCard(
          key: 'sol ring',
          name: 'Sol Ring',
          copies: 1,
          rarity: 'uncommon',
        ),
        'counterspell': CollectionCard(
          key: 'counterspell',
          name: 'Counterspell',
          copies: 1,
          rarity: 'common',
        ),
        'meren of clan nel toth': CollectionCard(
          key: 'meren of clan nel toth',
          name: 'Meren of Clan Nel Toth',
          copies: 1,
          rarity: 'mythic',
        ),
      },
    );
    final book = CardBook.empty.adding(const [
      CardData(name: 'Counterspell'),
    ], const []);

    expect(namesToLookUp(collection, book), [
      'Meren of Clan Nel Toth',
      'Sol Ring',
    ]);
  });

  test('the sample stand-in knows the sample cards and nothing else', () async {
    final answer = await const SampleScryfallClient().lookUp([
      'Talrand, Sky Summoner',
      'Black Lotus',
    ]);
    switch (answer) {
      case Ok(:final value):
        expect(value.found.single.canCommand, isTrue);
        expect(value.notFound, ['Black Lotus']);
      case Err():
        fail('The sample stand-in never fails.');
    }
  });
}
