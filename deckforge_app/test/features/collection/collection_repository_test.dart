import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/data/sample_collection.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store that can be told to refuse writes, and records what it saved.
class _FakeStore implements CollectionStore {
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

void main() {
  test('saves before publishing an import', () async {
    final store = _FakeStore();
    final repository = CollectionRepository(store);
    addTearDown(repository.dispose);
    final published = <Collection>[];
    final subscription = repository.watch().listen(published.add);
    addTearDown(subscription.cancel);

    final result = await repository.importManaBox(sampleManaBoxCsv);
    await Future<void>.delayed(Duration.zero);

    expect(result, isA<Ok<Collection, ImportFailure>>());
    expect(store.saved, isNotNull);
    expect(published.last.cards.containsKey('sol ring'), isTrue);
    expect(CollectionRepository(store).current, repository.current);
  });

  test('publishes nothing when the device refuses to save', () async {
    final repository = CollectionRepository(_FakeStore(refuse: true));
    addTearDown(repository.dispose);

    final result = await repository.importManaBox(sampleManaBoxCsv);

    expect(
      result,
      isA<Err<Collection, ImportFailure>>().having(
        (e) => e.failure,
        'failure',
        ImportFailure.storageFull,
      ),
    );
    expect(repository.current.isEmpty, isTrue);
  });
}
