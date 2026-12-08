import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/cards/data/card_data_repository.dart';
import 'package:deckforge/features/cards/data/scryfall_client.dart';
import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/presentation/collection_notifier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The card book, kept in step with every saved lookup.
final cardBookProvider = StreamNotifierProvider<CardBookNotifier, CardBook>(
  CardBookNotifier.new,
);

/// Publishes the repository's card book.
class CardBookNotifier extends StreamNotifier<CardBook> {
  @override
  Stream<CardBook> build() => ref.watch(cardDataRepositoryProvider).watch();
}

/// How many cards in the collection haven't been looked up yet.
final unlookedCardCountProvider = Provider<int>((ref) {
  final collection = ref.watch(collectionProvider).value ?? Collection.empty;
  final book = ref.watch(cardBookProvider).value ?? CardBook.empty;
  return namesToLookUp(collection, book).length;
});

/// Where looking cards up on Scryfall is up to.
sealed class LookupState {
  const LookupState();
}

/// No lookup running.
final class LookupIdle extends LookupState {
  /// Creates the idle state.
  const LookupIdle();
}

/// A lookup is running: [done] of [total] cards asked about so far.
@immutable
final class LookupRunning extends LookupState {
  /// Creates the running state.
  const LookupRunning({required this.done, required this.total});

  /// Cards asked about so far.
  final int done;

  /// Cards to ask about in all.
  final int total;

  @override
  bool operator ==(Object other) =>
      other is LookupRunning && other.done == done && other.total == total;

  @override
  int get hashCode => Object.hash(done, total);
}

/// The last lookup stopped early, for [reason].
@immutable
final class LookupFailed extends LookupState {
  /// Creates the failed state.
  const LookupFailed(this.reason);

  /// Why it stopped.
  final LookupFailure reason;

  @override
  bool operator ==(Object other) =>
      other is LookupFailed && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;
}

/// Looking cards up on Scryfall.
final cardLookupProvider = NotifierProvider<CardLookupNotifier, LookupState>(
  CardLookupNotifier.new,
);

/// Runs card lookups, one at a time.
class CardLookupNotifier extends Notifier<LookupState> {
  bool _stopRequested = false;

  @override
  LookupState build() => const LookupIdle();

  /// Looks up every card in the collection that hasn't been looked up.
  ///
  /// Does nothing if a lookup is already running or every card is known.
  Future<void> lookUpMissing() async {
    if (state is LookupRunning) return;
    final repository = ref.read(cardDataRepositoryProvider);
    final names = namesToLookUp(
      ref.read(collectionRepositoryProvider).current,
      repository.current,
    );
    if (names.isEmpty) {
      state = const LookupIdle();
      return;
    }
    _stopRequested = false;
    state = LookupRunning(done: 0, total: names.length);
    final result = await repository.lookUp(
      names,
      onProgress: (done, total) {
        if (ref.mounted) state = LookupRunning(done: done, total: total);
      },
      shouldStop: () => _stopRequested,
    );
    if (!ref.mounted) return;
    state = switch (result) {
      Ok() => const LookupIdle(),
      Err(:final failure) => LookupFailed(failure),
    };
  }

  /// Stops the running lookup after the batch it's on.
  void stop() => _stopRequested = true;
}
