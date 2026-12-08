import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/edhrec/data/edhrec_client.dart';
import 'package:deckforge/features/edhrec/data/edhrec_repository.dart';
import 'package:deckforge/features/edhrec/data/sample_edhrec.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:flutter_test/flutter_test.dart';

/// An EDHREC stand-in with a one-card deck for every commander, except
/// ones named "No Page", that records who it was asked about and can be
/// told to fail.
class _FakeEdhrec implements EdhrecClient {
  _FakeEdhrec({this.failOn});

  final String? failOn;
  final List<String> asked = [];

  @override
  Future<Result<AverageDeck?, EdhrecFailure>> averageDeck(
    String commander,
  ) async {
    asked.add(commander);
    if (commander == failOn) return const Err(EdhrecFailure.offline);
    if (commander.startsWith('No Page')) return const Ok(null);
    return const Ok(AverageDeck(cards: ['Sol Ring']));
  }
}

/// A store that can be told to refuse writes, and counts them.
class _FakeStore implements EdhrecStore {
  _FakeStore({this.refuse = false});

  final bool refuse;
  String? saved;
  int writes = 0;

  @override
  String? read() => saved;

  @override
  Future<bool> write(String text) async {
    writes++;
    if (refuse) return false;
    saved = text;
    return true;
  }
}

final DateTime _now = DateTime.utc(2026, 12, 8, 12);

List<String> _commanders(int count) => [
  for (var i = 0; i < count; i++) 'Commander $i',
];

void main() {
  test('asks about every commander and saves a few at a time', () async {
    final edhrec = _FakeEdhrec();
    final store = _FakeStore();
    final repository = EdhrecRepository(store, edhrec, () => _now);
    addTearDown(repository.dispose);
    final published = <EdhrecBook>[];
    final subscription = repository.watch().listen(published.add);
    addTearDown(subscription.cancel);

    final result = await repository.check([
      ..._commanders(25),
      'No Page Here',
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(result, isA<Ok<int, EdhrecFailure>>());
    expect(edhrec.asked, hasLength(26));
    expect(store.writes, lessThan(26));
    expect(published.last.entries, hasLength(26));
    expect(published.last.entryFor('No Page Here')!.deck, isNull);
    expect(published.last.entryFor('Commander 3')!.checkedAt, _now);
    expect(
      EdhrecRepository(store, edhrec, () => _now).current,
      repository.current,
    );
  });

  test('stops between rounds when asked', () async {
    final edhrec = _FakeEdhrec();
    final repository = EdhrecRepository(_FakeStore(), edhrec, () => _now);
    addTearDown(repository.dispose);

    await repository.check(
      _commanders(20),
      shouldStop: () => edhrec.asked.isNotEmpty,
    );

    expect(edhrec.asked, hasLength(EdhrecClient.concurrency));
    expect(repository.current.entries, hasLength(EdhrecClient.concurrency));
  });

  test('a failure keeps the answers before it and says why', () async {
    final repository = EdhrecRepository(
      _FakeStore(),
      _FakeEdhrec(failOn: 'Commander 5'),
      () => _now,
    );
    addTearDown(repository.dispose);

    final result = await repository.check(_commanders(10));

    expect(
      result,
      isA<Err<int, EdhrecFailure>>().having(
        (e) => e.failure,
        'failure',
        EdhrecFailure.offline,
      ),
    );
    // The first round, and the answer that came in before the failure.
    expect(repository.current.entries, hasLength(5));
  });

  test('publishes nothing when the device refuses to save', () async {
    final repository = EdhrecRepository(
      _FakeStore(refuse: true),
      _FakeEdhrec(),
      () => _now,
    );
    addTearDown(repository.dispose);

    final result = await repository.check(_commanders(3));

    expect(
      result,
      isA<Err<int, EdhrecFailure>>().having(
        (e) => e.failure,
        'failure',
        EdhrecFailure.storageFull,
      ),
    );
    expect(repository.current, EdhrecBook.empty);
  });

  test('the sample stand-in has decks for the sample commanders', () async {
    final answer = await const SampleEdhrecClient().averageDeck(
      'Meren of Clan Nel Toth',
    );
    switch (answer) {
      case Ok(:final value):
        expect(value?.cards, contains('Sol Ring'));
      case Err():
        fail('The sample stand-in never fails.');
    }
  });
}
