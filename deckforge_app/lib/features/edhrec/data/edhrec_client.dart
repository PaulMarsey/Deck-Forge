import 'dart:async';

import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Why asking EDHREC didn't work.
enum EdhrecFailure {
  /// EDHREC couldn't be reached: no connection, or it timed out.
  offline,

  /// EDHREC answered with an error, or with something unreadable.
  refused,

  /// The device wouldn't save what EDHREC sent, usually because it's full.
  storageFull,
}

/// Fetches EDHREC's average decks.
abstract interface class EdhrecClient {
  /// How many pages to fetch at once, as the website does.
  static const int concurrency = 4;

  /// The average deck for [commander], or null if EDHREC has none.
  Future<Result<AverageDeck?, EdhrecFailure>> averageDeck(String commander);
}

/// EDHREC's JSON pages over HTTP, the same ones the website reads.
///
/// A request turned away for going too fast (HTTP 429) waits three seconds
/// and tries once more, as the website does.
class HttpEdhrecClient implements EdhrecClient {
  /// Creates a client sending requests through [http].
  HttpEdhrecClient(this._http);

  final http.Client _http;

  static const Duration _backOff = Duration(seconds: 3);
  static const Duration _timeout = Duration(seconds: 30);

  // Browsers set their own User-Agent and refuse to let pages change it.
  static const Map<String, String> _headers = {
    'Accept': 'application/json',
    if (!kIsWeb) 'User-Agent': 'Deckforge/0.1 (Flutter; personal use)',
  };

  @override
  Future<Result<AverageDeck?, EdhrecFailure>> averageDeck(
    String commander,
  ) async {
    final address = Uri.https(
      'json.edhrec.com',
      '/pages/average-decks/${edhrecSlug(commander)}.json',
    );
    try {
      var response = await _get(address);
      if (response.statusCode == 429) {
        await Future<void>.delayed(_backOff);
        response = await _get(address);
      }
      if (response.statusCode == 404) return const Ok(null);
      if (response.statusCode != 200) return const Err(EdhrecFailure.refused);
      final deck = parseAverageDeck(response.body, commander);
      return Ok(deck.cards.isEmpty ? null : deck);
    } on FormatException {
      return const Err(EdhrecFailure.refused);
    } on TimeoutException {
      return const Err(EdhrecFailure.offline);
    } on http.ClientException {
      return const Err(EdhrecFailure.offline);
    }
  }

  Future<http.Response> _get(Uri address) =>
      _http.get(address, headers: _headers).timeout(_timeout);
}
