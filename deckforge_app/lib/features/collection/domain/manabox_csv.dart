import 'package:deckforge/core/result.dart';
import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:deckforge/features/collection/domain/collection.dart';

/// Splits CSV [text] into rows of fields.
///
/// Handles quoted fields, doubled quotes inside them, CRLF and LF line ends
/// and a leading byte-order mark. Blank rows are dropped.
List<List<String>> parseCsv(String text) {
  final source = text.startsWith('﻿') ? text.substring(1) : text;
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (quoted) {
      if (char != '"') {
        field.write(char);
      } else if (i + 1 < source.length && source[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (char == '"') {
      quoted = true;
    } else if (char == ',') {
      row.add(field.toString());
      field.clear();
    } else if (char == '\n' || char == '\r') {
      if (char == '\r' && i + 1 < source.length && source[i + 1] == '\n') i++;
      row.add(field.toString());
      field.clear();
      rows.add(row);
      row = <String>[];
    } else {
      field.write(char);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) {
    row.add(field.toString());
    rows.add(row);
  }
  return rows.where((r) => r.any((f) => f.trim().isNotEmpty)).toList();
}

/// Reads a ManaBox collection export.
///
/// The same rules as the website: binder cards are your collection, cards
/// in ManaBox decks are owned and also recorded as that deck, and cards in
/// ManaBox lists are wanted rather than owned.
Result<Collection, ImportFailure> parseManaBox(String text) {
  final rows = parseCsv(text);
  if (rows.isEmpty) return const Err(ImportFailure.empty);
  final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
  final nameAt = header.indexOf('name');
  if (nameAt < 0) return const Err(ImportFailure.noNameColumn);
  final columns = _Columns(
    name: nameAt,
    quantity: header.indexOf('quantity'),
    rarity: header.indexOf('rarity'),
    binder: header.indexOf('binder name'),
    binderType: header.indexOf('binder type'),
  );
  final builder = _CollectionBuilder();
  for (final row in rows.skip(1)) {
    builder.add(row, columns);
  }
  if (builder.isEmpty) return const Err(ImportFailure.empty);
  return Ok(builder.build());
}

class _Columns {
  const _Columns({
    required this.name,
    required this.quantity,
    required this.rarity,
    required this.binder,
    required this.binderType,
  });

  final int name;
  final int quantity;
  final int rarity;
  final int binder;
  final int binderType;
}

class _CollectionBuilder {
  final Map<String, CollectionCard> _cards = {};
  final Map<String, Map<String, int>> _decks = {};
  final Map<String, int> _wants = {};

  bool get isEmpty => _cards.isEmpty && _wants.isEmpty;

  void add(List<String> row, _Columns c) {
    String at(int index) => index >= 0 && index < row.length ? row[index] : '';
    final rawName = at(c.name);
    if (rawName.trim().isEmpty) return;
    final key = cardKey(rawName);
    final name = frontFace(rawName);
    final copies = int.tryParse(at(c.quantity).trim()) ?? 1;
    final type = at(c.binderType).toLowerCase();
    final binder = at(c.binder).trim();
    if (type.contains('list')) {
      _wants[name] = (_wants[name] ?? 0) + copies;
      return;
    }
    final card = _cards[key] ?? CollectionCard(key: key, name: name, copies: 0);
    final rarity = at(c.rarity).trim().toLowerCase();
    var binders = card.binders;
    if (type.contains('deck')) {
      final deck = _decks.putIfAbsent(
        binder.isEmpty ? 'ManaBox deck' : binder,
        () => <String, int>{},
      );
      deck[key] = (deck[key] ?? 0) + copies;
    } else if (binder.isNotEmpty) {
      binders = {...binders, binder: (binders[binder] ?? 0) + copies};
    }
    _cards[key] = card.copyWith(
      copies: card.copies + copies,
      rarity: rarity.isEmpty ? card.rarity : rarity,
      binders: binders,
    );
  }

  Collection build() => Collection(
    cards: Map.unmodifiable(_cards),
    decks: List.unmodifiable([
      for (final entry in _decks.entries)
        ManaBoxDeck(name: entry.key, cards: Map.unmodifiable(entry.value)),
    ]),
    wants: Map.unmodifiable(_wants),
  );
}
