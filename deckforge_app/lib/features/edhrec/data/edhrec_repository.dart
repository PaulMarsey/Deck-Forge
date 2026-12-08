import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:deckforge/core/clock.dart';
import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/data/collection_repository.dart';
import 'package:deckforge/features/edhrec/data/edhrec_client.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:deckforge/features/edhrec/domain/edhrec_book.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// EDHREC, reached over HTTP.
final edhrecClientProvider = Provider<EdhrecClient>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return HttpEdhrecClient(client);
});

/// The EDHREC repository.
final edhrecRepositoryProvider = Provider<EdhrecRepository>((ref) {
  final repository = EdhrecRepository(
    PreferencesEdhrecStore(ref.watch(sharedPreferencesProvider)),
    ref.watch(edhrecClientProvider),
    ref.watch(clockProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

/// Where the EDHREC book's saved text lives.
abstract interface class EdhrecStore {
  /// The saved text, or null when nothing is saved.
  String? read();

  /// Saves [text], replacing what was there. Returns false if it failed.
  Future<bool> write(String text);
}

/// An EDHREC store backed by the device's saved settings.
class PreferencesEdhrecStore implements EdhrecStore {
  /// Creates a store over [prefs].
  const PreferencesEdhrecStore(this.prefs);

  /// The device's saved settings.
  final SharedPreferences prefs;

  static const String _key = 'deckforge.edhrec';

  @override
  String? read() => prefs.getString(_key);

  @override
  Future<bool> write(String text) => prefs.setString(_key, text);
}

/// The saved EDHREC book's format version.
const int edhrecBookVersion = 1;

/// [book] as text to save.
String encodeEdhrecBook(EdhrecBook book) => jsonEncode({
  'v': edhrecBookVersion,
  'decks': {
    for (final MapEntry(:key, :value) in book.entries.entries)
      key: {
        't': value.checkedAt.millisecondsSinceEpoch,
        'd': ?value.deck?.toJson(),
      },
  },
});

/// The EDHREC book saved in [text], or null if there isn't one in this
/// version's format.
EdhrecBook? decodeEdhrecBook(String? text) {
  if (text == null || text.isEmpty) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, Object?> || decoded['v'] != edhrecBookVersion) {
    return null;
  }
  final decks = decoded['decks'];
  return EdhrecBook(
    entries: Map.unmodifiable({
      if (decks is Map<String, Object?>)
        for (final MapEntry(:key, :value) in decks.entries)
          if (value case {'t': final int at})
            key: EdhrecEntry(
              checkedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
              deck: value is Map<String, Object?>
                  ? averageDeckFromJson(value['d'])
                  : null,
            ),
    }),
  );
}

/// How far a check has got: [done] of [total] commanders.
typedef CheckProgress = void Function(int done, int total);

/// The single route by which what EDHREC said is kept.
///
/// Answers are saved a few at a time, first, and only then published, so a
/// watcher never sees EDHREC data that isn't on the device.
class EdhrecRepository {
  /// Creates a repository over a store and EDHREC, loading what the store
  /// holds, with a clock for when each answer came.
  EdhrecRepository(this._store, this._edhrec, this._now)
    : _book = decodeEdhrecBook(_store.read()) ?? EdhrecBook.empty;

  final EdhrecStore _store;
  final EdhrecClient _edhrec;
  final DateTime Function() _now;
  final StreamController<EdhrecBook> _changes = StreamController.broadcast();
  EdhrecBook _book;

  // How many answers to gather before saving them together.
  static const int _saveEvery = 12;

  /// The book now.
  EdhrecBook get current => _book;

  /// The book now, then every change after it.
  Stream<EdhrecBook> watch() {
    StreamSubscription<EdhrecBook>? changes;
    late final StreamController<EdhrecBook> controller;
    controller = StreamController<EdhrecBook>(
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

  /// Asks EDHREC about [commanders], a few at once.
  ///
  /// Reports progress to [onProgress] and stops between rounds once
  /// [shouldStop] says so. Returns how many commanders were checked.
  Future<Result<int, EdhrecFailure>> check(
    List<String> commanders, {
    CheckProgress? onProgress,
    bool Function()? shouldStop,
  }) async {
    var done = 0;
    final pending = <String, EdhrecEntry>{};
    onProgress?.call(done, commanders.length);
    while (done < commanders.length && !(shouldStop?.call() ?? false)) {
      final round = commanders.sublist(
        done,
        math.min(done + EdhrecClient.concurrency, commanders.length),
      );
      final answers = await Future.wait(round.map(_edhrec.averageDeck));
      for (var i = 0; i < round.length; i++) {
        final answer = answers[i];
        if (answer case Err(failure: final reason)) {
          await _save(pending);
          return Err(reason);
        }
        if (answer case Ok(:final value)) {
          pending[edhrecSlug(round[i])] = EdhrecEntry(
            checkedAt: _now(),
            deck: value,
          );
        }
      }
      done += round.length;
      if (pending.length >= _saveEvery && !await _save(pending)) {
        return const Err(EdhrecFailure.storageFull);
      }
      onProgress?.call(done, commanders.length);
    }
    if (!await _save(pending)) return const Err(EdhrecFailure.storageFull);
    return Ok(done);
  }

  /// Saves and publishes [pending], then empties it. Returns false if the
  /// device wouldn't save it.
  Future<bool> _save(Map<String, EdhrecEntry> pending) async {
    if (pending.isEmpty) return true;
    final next = _book.adding(pending);
    if (!await _store.write(encodeEdhrecBook(next))) return false;
    pending.clear();
    _book = next;
    _changes.add(next);
    return true;
  }

  /// Releases the change stream.
  void dispose() => unawaited(_changes.close());
}
