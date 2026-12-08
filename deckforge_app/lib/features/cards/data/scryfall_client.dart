import 'dart:async';
import 'dart:convert';

import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/cards/domain/card_data.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Why a card lookup didn't finish.
enum LookupFailure {
  /// Scryfall couldn't be reached: no connection, or it timed out.
  offline,

  /// Scryfall answered with an error, or with something unreadable.
  refused,

  /// The device wouldn't save the card data, usually because it's full.
  storageFull,
}

/// What Scryfall said about one batch of names.
@immutable
class ScryfallBatch {
  /// Creates a batch result.
  const ScryfallBatch({required this.found, required this.notFound});

  /// The cards it recognised.
  final List<CardData> found;

  /// The names it didn't recognise.
  final List<String> notFound;
}

/// Looks cards up on Scryfall.
abstract interface class ScryfallClient {
  /// The most names one [lookUp] call takes.
  static const int batchSize = 75;

  /// Looks up to [batchSize] cards up by name.
  Future<Result<ScryfallBatch, LookupFailure>> lookUp(List<String> names);
}

/// Reads Scryfall's answer to a `/cards/collection` request.
///
/// Throws a [FormatException] if [body] isn't one.
ScryfallBatch parseScryfallCollection(String body) {
  final Object? decoded = jsonDecode(body);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Not a Scryfall card list');
  }
  final data = decoded['data'];
  final notFound = decoded['not_found'];
  return ScryfallBatch(
    found: [
      if (data is List<Object?>)
        for (final item in data)
          if (item is Map<String, Object?>) ?cardDataFromScryfall(item),
    ],
    notFound: [
      if (notFound is List<Object?>)
        for (final item in notFound)
          if (item is Map<String, Object?>)
            if (item['name'] case final String name) name,
    ],
  );
}

/// Scryfall's API over HTTP.
///
/// Scryfall allows two collection requests a second, so requests start at
/// least 520 ms apart, and one that's turned away for going too fast (HTTP
/// 429) waits two seconds and tries once more, as the website does.
class HttpScryfallClient implements ScryfallClient {
  /// Creates a client sending requests through [http].
  HttpScryfallClient(this._http);

  final http.Client _http;
  final Stopwatch _sinceLast = Stopwatch();

  static const Duration _spacing = Duration(milliseconds: 520);
  static const Duration _backOff = Duration(seconds: 2);
  static const Duration _timeout = Duration(seconds: 30);

  static final Uri _collection = Uri.https(
    'api.scryfall.com',
    '/cards/collection',
  );

  // Browsers set their own User-Agent and refuse to let pages change it.
  static const Map<String, String> _headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (!kIsWeb) 'User-Agent': 'Deckforge/0.1 (Flutter; personal use)',
  };

  @override
  Future<Result<ScryfallBatch, LookupFailure>> lookUp(
    List<String> names,
  ) async {
    final body = jsonEncode({
      'identifiers': [
        for (final name in names) {'name': name},
      ],
    });
    try {
      var response = await _post(body);
      if (response.statusCode == 429) {
        await Future<void>.delayed(_backOff);
        response = await _post(body);
      }
      if (response.statusCode != 200) return const Err(LookupFailure.refused);
      return Ok(parseScryfallCollection(response.body));
    } on FormatException {
      return const Err(LookupFailure.refused);
    } on TimeoutException {
      return const Err(LookupFailure.offline);
    } on http.ClientException {
      return const Err(LookupFailure.offline);
    }
  }

  Future<http.Response> _post(String body) async {
    if (_sinceLast.isRunning && _sinceLast.elapsed < _spacing) {
      await Future<void>.delayed(_spacing - _sinceLast.elapsed);
    }
    _sinceLast
      ..reset()
      ..start();
    return _http
        .post(_collection, headers: _headers, body: body)
        .timeout(_timeout);
  }
}
