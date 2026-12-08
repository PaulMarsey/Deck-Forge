/// The key a card is stored under: its front face, lower case, accents
/// removed, trimmed.
///
/// Matches the Deckforge website's keys, so data copied from it lines up.
/// Dart has no Unicode normaliser, so accented Latin letters are mapped
/// directly; that covers every accent used in Magic card names.
String cardKey(String name) => plainLower(name.split(' // ').first.trim());

/// [text] in lower case with accents removed from Latin letters, for
/// comparing names and searches without caring about either.
String plainLower(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_plain[char] ?? char);
  }
  return buffer.toString();
}

/// The front face of [name], trimmed, as shown to people.
String frontFace(String name) => name.split(' // ').first.trim();

/// Accented letters, grouped under the plain letter each becomes.
const Map<String, String> _accented = {
  'a': 'àáâãäå',
  'c': 'ç',
  'e': 'èéêë',
  'i': 'ìíîï',
  'n': 'ñ',
  'o': 'òóôõö',
  'u': 'ùúûü',
  'y': 'ýÿ',
};

final Map<String, String> _plain = {
  for (final MapEntry(key: plain, value: letters) in _accented.entries)
    for (final letter in letters.split('')) letter: plain,
};
