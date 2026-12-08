import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:flutter/foundation.dart';

/// What Deckforge knows about a card, looked up on Scryfall.
///
/// Rules text and pictures are kept only for cards that can be a commander,
/// so the saved card data stays small enough for any device.
@immutable
class CardData {
  /// Creates card data.
  const CardData({
    required this.name,
    this.colorIdentity = '',
    this.typeLine = '',
    this.manaValue = 0,
    this.manaCost = '',
    this.canCommand = false,
    this.commanderLegal = true,
    this.gameChanger = false,
    this.oracleText = '',
    this.imageUrl = '',
    this.artUrl = '',
    this.artist = '',
    this.priceEur = '',
    this.scryfallUrl = '',
  });

  /// The card's name, front face only.
  final String name;

  /// Colour identity letters in WUBRG order; empty for colourless.
  final String colorIdentity;

  /// The full type line.
  final String typeLine;

  /// The mana value.
  final double manaValue;

  /// The mana cost, such as `{1}{W}{U}{B}`.
  final String manaCost;

  /// Whether it can be a commander.
  final bool canCommand;

  /// Whether it's allowed in Commander.
  final bool commanderLegal;

  /// Whether it's on the Commander Game Changers list.
  final bool gameChanger;

  /// Rules text, kept for commanders only.
  final String oracleText;

  /// A picture of the whole card, kept for commanders only.
  final String imageUrl;

  /// A crop of the card's art, kept for commanders only.
  final String artUrl;

  /// Who painted the art, kept for commanders only.
  final String artist;

  /// Cardmarket's price in euros as Scryfall reports it, or empty.
  final String priceEur;

  /// The card's page on Scryfall, kept for commanders only.
  final String scryfallUrl;

  /// The storage key, matching the collection's.
  String get key => cardKey(name);

  /// The card as saved on the device. Empty fields are left out.
  Map<String, Object?> toJson() => {
    'n': name,
    if (colorIdentity.isNotEmpty) 'ci': colorIdentity,
    if (typeLine.isNotEmpty) 't': typeLine,
    if (manaValue != 0) 'mv': manaValue,
    if (manaCost.isNotEmpty) 'mc': manaCost,
    if (canCommand) 'cmd': true,
    if (!commanderLegal) 'legal': false,
    if (gameChanger) 'gc': true,
    if (oracleText.isNotEmpty) 'o': oracleText,
    if (imageUrl.isNotEmpty) 'img': imageUrl,
    if (artUrl.isNotEmpty) 'art': artUrl,
    if (artist.isNotEmpty) 'by': artist,
    if (priceEur.isNotEmpty) 'eur': priceEur,
    if (scryfallUrl.isNotEmpty) 'uri': scryfallUrl,
  };

  @override
  bool operator ==(Object other) =>
      other is CardData &&
      other.name == name &&
      other.colorIdentity == colorIdentity &&
      other.typeLine == typeLine &&
      other.manaValue == manaValue &&
      other.manaCost == manaCost &&
      other.canCommand == canCommand &&
      other.commanderLegal == commanderLegal &&
      other.gameChanger == gameChanger &&
      other.oracleText == oracleText &&
      other.imageUrl == imageUrl &&
      other.artUrl == artUrl &&
      other.artist == artist &&
      other.priceEur == priceEur &&
      other.scryfallUrl == scryfallUrl;

  @override
  int get hashCode => Object.hash(
    name,
    colorIdentity,
    typeLine,
    manaValue,
    manaCost,
    canCommand,
    commanderLegal,
    gameChanger,
    oracleText,
    imageUrl,
    artUrl,
    artist,
    priceEur,
    scryfallUrl,
  );
}

/// Reads one card from Scryfall's API, or null if [json] isn't a card.
///
/// A card can be a commander if it's a legendary creature or says it can be
/// your commander, the same test the Deckforge website uses. Only a
/// Commander ban makes it illegal, also as the website does.
CardData? cardDataFromScryfall(Map<String, Object?> json) {
  final fullName = json['name'];
  if (fullName is! String || fullName.trim().isEmpty) return null;
  final faces = [
    for (final face in _list(json['card_faces']))
      if (face is Map<String, Object?>) face,
  ];
  final front = faces.isEmpty ? const <String, Object?>{} : faces.first;
  final typeLine = _string(json['type_line']);
  final oracle = [
    _string(json['oracle_text']),
    for (final face in faces) _string(face['oracle_text']),
  ].where((text) => text.isNotEmpty).join('\n');
  final canCommand =
      _legendaryCreature.hasMatch(typeLine) ||
      oracle.toLowerCase().contains('can be your commander');
  final images = _map(json['image_uris']) ?? _map(front['image_uris']);
  final legalities = _map(json['legalities']);
  final prices = _map(json['prices']);
  final eur = _string(prices?['eur']);
  final cost = _string(json['mana_cost']);
  final artist = _string(json['artist']);
  return CardData(
    name: frontFace(fullName),
    colorIdentity: wubrg(_list(json['color_identity']).whereType<String>()),
    typeLine: typeLine,
    manaValue: _double(json['cmc']),
    manaCost: cost.isNotEmpty ? cost : _string(front['mana_cost']),
    canCommand: canCommand,
    commanderLegal: legalities?['commander'] != 'banned',
    gameChanger: json['game_changer'] == true,
    oracleText: canCommand ? oracle : '',
    imageUrl: canCommand ? _string(images?['normal']) : '',
    artUrl: canCommand ? _string(images?['art_crop']) : '',
    artist: !canCommand
        ? ''
        : artist.isNotEmpty
        ? artist
        : _string(front['artist']),
    priceEur: eur.isNotEmpty ? eur : _string(prices?['eur_foil']),
    scryfallUrl: canCommand ? _string(json['scryfall_uri']) : '',
  );
}

/// Reads card data saved by [CardData.toJson], or null if [json] isn't that.
CardData? cardDataFromJson(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final name = json['n'];
  if (name is! String || name.isEmpty) return null;
  return CardData(
    name: name,
    colorIdentity: _string(json['ci']),
    typeLine: _string(json['t']),
    manaValue: _double(json['mv']),
    manaCost: _string(json['mc']),
    canCommand: json['cmd'] == true,
    commanderLegal: json['legal'] != false,
    gameChanger: json['gc'] == true,
    oracleText: _string(json['o']),
    imageUrl: _string(json['img']),
    artUrl: _string(json['art']),
    artist: _string(json['by']),
    priceEur: _string(json['eur']),
    scryfallUrl: _string(json['uri']),
  );
}

/// The colour letters in [letters] in WUBRG order, each once, ignoring
/// anything that isn't W, U, B, R or G.
String wubrg(Iterable<String> letters) {
  final present = letters.map((letter) => letter.toUpperCase()).toSet();
  return [
    for (final letter in const ['W', 'U', 'B', 'R', 'G'])
      if (present.contains(letter)) letter,
  ].join();
}

final RegExp _legendaryCreature = RegExp(
  'legendary.*creature',
  caseSensitive: false,
);

String _string(Object? value) => value is String ? value : '';

double _double(Object? value) => value is num ? value.toDouble() : 0;

List<Object?> _list(Object? value) =>
    value is List<Object?> ? value : const [];

Map<String, Object?>? _map(Object? value) =>
    value is Map<String, Object?> ? value : null;
