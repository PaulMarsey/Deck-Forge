import 'dart:async';

import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/data/collection_codec.dart';
import 'package:deckforge/features/collection/domain/collection.dart';
import 'package:deckforge/features/collection/domain/legacy_deckforge.dart';
import 'package:deckforge/features/collection/domain/manabox_csv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The device's saved settings store. Overridden in `main()`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider.'),
);

/// The collection repository.
final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  final repository = CollectionRepository(
    PreferencesCollectionStore(ref.watch(sharedPreferencesProvider)),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

/// Where a collection's saved text lives.
abstract interface class CollectionStore {
  /// The saved text, or null when nothing is saved.
  String? read();

  /// Saves [text], replacing what was there. Returns false if it failed.
  Future<bool> write(String text);
}

/// A collection store backed by the device's saved settings.
class PreferencesCollectionStore implements CollectionStore {
  /// Creates a store over [prefs].
  const PreferencesCollectionStore(this.prefs);

  /// The device's saved settings.
  final SharedPreferences prefs;

  static const String _key = 'deckforge.collection';

  @override
  String? read() => prefs.getString(_key);

  @override
  Future<bool> write(String text) => prefs.setString(_key, text);
}

/// The single route by which the collection is changed.
///
/// Every change is saved first and only then published, so a watcher never
/// sees a collection that isn't on disk.
class CollectionRepository {
  /// Creates a repository over a store, loading what it holds.
  CollectionRepository(this._store)
    : _current = decodeCollection(_store.read()) ?? Collection.empty;

  final CollectionStore _store;
  final StreamController<Collection> _changes = StreamController.broadcast();
  Collection _current;

  /// The collection now.
  Collection get current => _current;

  /// The collection now, then every change after it.
  ///
  /// The listener is subscribed to changes the moment it starts listening,
  /// so a change made straight afterwards can't slip past it.
  Stream<Collection> watch() {
    StreamSubscription<Collection>? changes;
    late final StreamController<Collection> controller;
    controller = StreamController<Collection>(
      onListen: () {
        controller.add(_current);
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

  /// Replaces the collection with a ManaBox export's contents.
  Future<Result<Collection, ImportFailure>> importManaBox(String csv) {
    return _replaceWith(parseManaBox(csv));
  }

  /// Replaces the collection with what the Deckforge website saved.
  Future<Result<Collection, ImportFailure>> importLegacy(String? saved) {
    return _replaceWith(parseLegacyDeckforge(saved));
  }

  Future<Result<Collection, ImportFailure>> _replaceWith(
    Result<Collection, ImportFailure> parsed,
  ) async {
    switch (parsed) {
      case Err():
        return parsed;
      case Ok(:final value):
        final saved = await _store.write(encodeCollection(value));
        if (!saved) return const Err(ImportFailure.storageFull);
        _current = value;
        _changes.add(value);
        return parsed;
    }
  }

  /// Releases the change stream.
  void dispose() => unawaited(_changes.close());
}
