import 'dart:async';
import 'dart:math' as math;

import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/cards/data/card_book_codec.dart';
import 'package:deckforge/features/cards/data/scryfall_client.dart';
import 'package:deckforge/features/cards/domain/card_book.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Scryfall, reached over HTTP.
final scryfallClientProvider = Provider<ScryfallClient>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return HttpScryfallClient(client);
});

/// The card data repository.
final cardDataRepositoryProvider = Provider<CardDataRepository>((ref) {
  final repository = CardDataRepository(
    PreferencesCardDataStore(ref.watch(sharedPreferencesProvider)),
    ref.watch(scryfallClientProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

/// Where the card book's saved text lives.
abstract interface class CardDataStore {
  /// The saved text, or null when nothing is saved.
  String? read();

  /// Saves [text], replacing what was there. Returns false if it failed.
  Future<bool> write(String text);
}

/// A card data store backed by the device's saved settings.
class PreferencesCardDataStore implements CardDataStore {
  /// Creates a store over [prefs].
  const PreferencesCardDataStore(this.prefs);

  /// The device's saved settings.
  final SharedPreferences prefs;

  static const String _key = 'deckforge.cards';

  @override
  String? read() => prefs.getString(_key);

  @override
  Future<bool> write(String text) => prefs.setString(_key, text);
}

/// How far a lookup has got: [done] of [total] names asked about.
typedef LookupProgress = void Function(int done, int total);

/// The single route by which card data changes.
///
/// Each batch Scryfall answers is saved first and only then published, so a
/// watcher never sees card data that isn't on the device.
class CardDataRepository {
  /// Creates a repository over a store and Scryfall, loading what the
  /// store holds.
  CardDataRepository(this._store, this._scryfall)
    : _book = decodeCardBook(_store.read()) ?? CardBook.empty;

  final CardDataStore _store;
  final ScryfallClient _scryfall;
  final StreamController<CardBook> _changes = StreamController.broadcast();
  CardBook _book;

  /// The card book now.
  CardBook get current => _book;

  /// The card book now, then every change after it.
  Stream<CardBook> watch() {
    StreamSubscription<CardBook>? changes;
    late final StreamController<CardBook> controller;
    controller = StreamController<CardBook>(
      onListen: () {
        controller.add(_book);
        changes = _changes.stream.listen(
          controller.add,
          onDone: () => unawaited(controller.close()),
        );
      },
      onCancel: () async {
        await changes?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  /// Looks [names] up on Scryfall a batch at a time, saving after each.
  ///
  /// Reports progress to [onProgress] and stops between batches once
  /// [shouldStop] says so. Names Scryfall doesn't answer for are marked
  /// unknown, so they aren't asked about again. Returns how many names
  /// were asked about.
  Future<Result<int, LookupFailure>> lookUp(
    List<String> names, {
    LookupProgress? onProgress,
    bool Function()? shouldStop,
  }) async {
    var done = 0;
    onProgress?.call(done, names.length);
    while (done < names.length) {
      if (shouldStop?.call() ?? false) break;
      final end = math.min(done + ScryfallClient.batchSize, names.length);
      final batch = names.sublist(done, end);
      final answer = await _scryfall.lookUp(batch);
      switch (answer) {
        case Err(:final failure):
          return Err(failure);
        case Ok(:final value):
          final next = _book.adding(value.found, [
            ...value.notFound.map(cardKey),
            // Anything it neither found nor listed as missing is unknown too.
            ...batch.map(cardKey),
          ]);
          if (!await _store.write(encodeCardBook(next))) {
            return const Err(LookupFailure.storageFull);
          }
          _book = next;
          _changes.add(next);
      }
      done = end;
      onProgress?.call(done, names.length);
    }
    return Ok(done);
  }

  /// Releases the change stream.
  void dispose() => unawaited(_changes.close());
}
