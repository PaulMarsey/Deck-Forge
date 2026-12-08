import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The collection, kept in step with every saved change.
final collectionProvider =
    StreamNotifierProvider<CollectionNotifier, Collection>(
      CollectionNotifier.new,
    );

/// Publishes the repository's collection.
class CollectionNotifier extends StreamNotifier<Collection> {
  @override
  Stream<Collection> build() => ref.watch(collectionRepositoryProvider).watch();
}

/// What the collection search box holds.
final collectionQueryProvider =
    NotifierProvider<CollectionQueryNotifier, String>(
      CollectionQueryNotifier.new,
    );

/// Owns the collection search text.
class CollectionQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  /// The search text.
  String get query => state;
  set query(String value) => state = value;
}

/// The cards to show: the collection filtered by the search, A to Z.
///
/// Worked out on read rather than stored, so it can never fall out of step
/// with the collection.
final visibleCardsProvider = Provider<List<CollectionCard>>((ref) {
  final collection = ref.watch(collectionProvider).value ?? Collection.empty;
  final query = ref.watch(collectionQueryProvider).trim().toLowerCase();
  final cards = [
    for (final card in collection.cards.values)
      if (query.isEmpty ||
          card.name.toLowerCase().contains(query) ||
          card.typeLine.toLowerCase().contains(query))
        card,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return cards;
});
