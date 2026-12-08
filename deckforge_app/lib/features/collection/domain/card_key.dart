/// The key a card is stored under: its front face, lower case, accents
/// removed, trimmed.
///
/// Matches the Deckforge website's keys, so data copied from it lines up.
/// Dart has no Unicode normaliser, so accented Latin letters are mapped
/// directly; that covers every accent used in Magic card names.
String cardKey(String name) {
  final front = name.split(' // ').first;
  final buffer = StringBuffer();
  for (final rune in front.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_plain[char] ?? char);
  }
  return buffer.toString().trim().toLowerCase();
}

/// The front face of [name], trimmed, as shown to people.
String frontFace(String name) => name.split(' // ').first.trim();

const Map<String, String> _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
  'À': 'A', 'Á': 'A', 'Â': 'A', 'Ã': 'A', 'Ä': 'A', 'Å': 'A',
  'ç': 'c', 'Ç': 'C',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'È': 'E', 'É': 'E', 'Ê': 'E', 'Ë': 'E',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'Ì': 'I', 'Í': 'I', 'Î': 'I', 'Ï': 'I',
  'ñ': 'n', 'Ñ': 'N',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'Ò': 'O', 'Ó': 'O', 'Ô': 'O', 'Õ': 'O', 'Ö': 'O',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
  'Ù': 'U', 'Ú': 'U', 'Û': 'U', 'Ü': 'U',
  'ý': 'y', 'ÿ': 'y', 'Ý': 'Y',
};
