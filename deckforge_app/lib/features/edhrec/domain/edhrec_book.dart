import 'package:deckforge/features/edhrec/domain/average_deck.dart';
import 'package:flutter/foundation.dart';

/// What EDHREC said about one commander, and when.
@immutable
class EdhrecEntry {
  /// Creates an entry.
  const EdhrecEntry({required this.checkedAt, this.deck});

  /// When EDHREC was asked.
  final DateTime checkedAt;

  /// The average deck, or null if EDHREC had none.
  final AverageDeck? deck;

  /// Whether this is recent enough to use without asking again: a week for
  /// a deck, two days when EDHREC had none, as the website does.
  bool isFreshAt(DateTime now) =>
      now.difference(checkedAt) < (deck == null ? _noneFor : _deckFor);

  static const Duration _deckFor = Duration(days: 7);
  static const Duration _noneFor = Duration(days: 2);

  @override
  bool operator ==(Object other) =>
      other is EdhrecEntry &&
      other.checkedAt == checkedAt &&
      other.deck == deck;

  @override
  int get hashCode => Object.hash(checkedAt, deck);
}

/// Everything EDHREC has said, by commander slug (see [edhrecSlug]).
@immutable
class EdhrecBook {
  /// Creates a book.
  const EdhrecBook({this.entries = const {}});

  /// Nothing asked yet.
  static const EdhrecBook empty = EdhrecBook();

  /// Entries by commander slug.
  final Map<String, EdhrecEntry> entries;

  /// The entry for the commander called [name], if EDHREC was asked.
  EdhrecEntry? entryFor(String name) => entries[edhrecSlug(name)];

  /// This book with [added] entries, by slug, replacing older ones.
  EdhrecBook adding(Map<String, EdhrecEntry> added) =>
      EdhrecBook(entries: Map.unmodifiable({...entries, ...added}));

  @override
  bool operator ==(Object other) =>
      other is EdhrecBook && mapEquals(other.entries, entries);

  @override
  int get hashCode => Object.hashAllUnordered(
    entries.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Which of [commanders] EDHREC needs asking about at [now]: never asked,
/// or asked too long ago.
List<String> commandersToCheck(
  Iterable<String> commanders,
  EdhrecBook book,
  DateTime now,
) => [
  for (final name in commanders)
    if (!(book.entryFor(name)?.isFreshAt(now) ?? false)) name,
];
