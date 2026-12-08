import 'package:deckforge/core/clock.dart';
import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/cards/data/card_data_repository.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/edhrec/data/edhrec_client.dart';
import 'package:deckforge/features/edhrec/data/edhrec_repository.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What EDHREC has said, kept in step with every saved answer.
final edhrecBookProvider =
    StreamNotifierProvider<EdhrecBookNotifier, EdhrecBook>(
      EdhrecBookNotifier.new,
    );

/// Publishes the repository's EDHREC book.
class EdhrecBookNotifier extends StreamNotifier<EdhrecBook> {
  @override
  Stream<EdhrecBook> build() => ref.watch(edhrecRepositoryProvider).watch();
}

/// Where checking commanders against EDHREC is up to.
sealed class EdhrecCheckState {
  const EdhrecCheckState();
}

/// No check running.
final class EdhrecCheckIdle extends EdhrecCheckState {
  /// Creates the idle state.
  const EdhrecCheckIdle();
}

/// A check is running: [done] of [total] commanders asked about so far.
@immutable
final class EdhrecCheckRunning extends EdhrecCheckState {
  /// Creates the running state.
  const EdhrecCheckRunning({required this.done, required this.total});

  /// Commanders asked about so far.
  final int done;

  /// Commanders to ask about in all.
  final int total;

  @override
  bool operator ==(Object other) =>
      other is EdhrecCheckRunning && other.done == done && other.total == total;

  @override
  int get hashCode => Object.hash(done, total);
}

/// The last check stopped early, for [reason].
@immutable
final class EdhrecCheckFailed extends EdhrecCheckState {
  /// Creates the failed state.
  const EdhrecCheckFailed(this.reason);

  /// Why it stopped.
  final EdhrecFailure reason;

  @override
  bool operator ==(Object other) =>
      other is EdhrecCheckFailed && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;
}

/// Checking commanders against EDHREC.
final edhrecCheckProvider =
    NotifierProvider<EdhrecCheckNotifier, EdhrecCheckState>(
      EdhrecCheckNotifier.new,
    );

/// Runs EDHREC checks, one at a time.
class EdhrecCheckNotifier extends Notifier<EdhrecCheckState> {
  bool _stopRequested = false;
  bool _askedAgain = false;

  @override
  EdhrecCheckState build() => const EdhrecCheckIdle();

  /// Asks EDHREC about every commander in the collection it hasn't been
  /// asked about lately.
  ///
  /// Asked while a check runs, it checks again afterwards, so commanders
  /// that turn up meanwhile (as card data arrives) aren't missed.
  Future<void> checkMissing() async {
    if (state is EdhrecCheckRunning) {
      _askedAgain = true;
      return;
    }
    final repository = ref.read(edhrecRepositoryProvider);
    do {
      _askedAgain = false;
      _stopRequested = false;
      final names = commandersToCheck(
        [
          for (final option in commandersIn(
            ref.read(collectionRepositoryProvider).current,
            ref.read(cardDataRepositoryProvider).current,
          ))
            option.card.name,
        ],
        repository.current,
        ref.read(clockProvider)(),
      );
      if (names.isEmpty) break;
      state = EdhrecCheckRunning(done: 0, total: names.length);
      final result = await repository.check(
        names,
        onProgress: (done, total) {
          if (ref.mounted) state = EdhrecCheckRunning(done: done, total: total);
        },
        shouldStop: () => _stopRequested,
      );
      if (!ref.mounted) return;
      if (result case Err(failure: final reason)) {
        state = EdhrecCheckFailed(reason);
        return;
      }
    } while (_askedAgain && !_stopRequested);
    state = const EdhrecCheckIdle();
  }

  /// Stops the running check after the round it's on.
  void stop() => _stopRequested = true;
}
