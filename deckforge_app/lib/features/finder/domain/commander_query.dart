import 'package:deckforge/features/collection/domain/card_key.dart';
import 'package:deckforge/features/finder/domain/commanders.dart';
import 'package:flutter/foundation.dart';

/// A search over commanders, read the way the website's deck finder reads
/// it. Every word has to match.
///
/// Colour words match colour identity: "green" means it has green,
/// "mono red" means only red, guild, shard and wedge names and letter codes
/// ("Golgari", "Esper", "bg") mean exactly those colours, and "colourless"
/// and "three colour" mean what they say. Any other word matches the name
/// or type line, so creature types work, plural or not, or one of the
/// commander's EDHREC themes.
@immutable
class CommanderQuery {
  const CommanderQuery._(this._words);

  /// Reads [text] as a search.
  factory CommanderQuery.parse(String text) {
    var folded = plainLower(text).replaceAll(RegExp("[’']"), '');
    folded = folded.replaceAllMapped(
      RegExp(r'\b(one|two|three|four|five|[1-5])[\s-]*colou?rs?\b'),
      (match) => ' #${_numbers[match[1]] ?? match[1]} ',
    );
    folded = folded.replaceAllMapped(
      RegExp(r'\bmono[\s-]+(?=white|blue|black|red|green)'),
      (_) => 'mono',
    );
    return CommanderQuery._([
      for (final word in folded.split(RegExp(r'[\s,]+')))
        if (word.isNotEmpty) _QueryWord.parse(word),
    ]);
  }

  final List<_QueryWord> _words;

  /// Whether the search is empty, matching everything.
  bool get isEmpty => _words.isEmpty;

  /// Whether [option] matches every word, with its EDHREC [themes] (such
  /// as Aristocrats) counting as text to match.
  bool matches(CommanderOption option, {List<String> themes = const []}) {
    if (_words.isEmpty) return true;
    final colours = _colourKey(option.colorIdentity);
    final text = plainLower(
      [option.card.name, option.data.typeLine, ...themes].join(' '),
    );
    return _words.every((word) => word.matches(colours, text));
  }
}

/// One word of a search.
class _QueryWord {
  const _QueryWord({this.colours, this.texts = const []});

  /// Reads one folded word.
  factory _QueryWord.parse(String word) {
    if (RegExp(r'^#[1-5]$').hasMatch(word)) {
      final count = int.parse(word.substring(1));
      return _QueryWord(colours: (key) => key.length == count);
    }
    if (word == 'colourless' || word == 'colorless') {
      return _QueryWord(colours: (key) => key.isEmpty);
    }
    if (word == 'mono') return _QueryWord(colours: (key) => key.length <= 1);
    final colour = _colourWords[word];
    if (colour != null) {
      return _QueryWord(colours: (key) => key.contains(colour));
    }
    final mono = _monoWord.firstMatch(word);
    if (mono != null) {
      final only = _colourWords[mono[1]];
      return _QueryWord(colours: (key) => key == only);
    }
    final group = _groups[word];
    if (group != null) {
      final exact = _colourKey(group);
      return _QueryWord(colours: (key) => key == exact);
    }
    final code =
        RegExp(r'^[wubrg]{2,5}$').hasMatch(word) &&
            word.split('').toSet().length == word.length
        ? _colourKey(word)
        : null;
    return _QueryWord(
      colours: code == null ? null : (key) => key == code,
      texts: _textForms(word),
    );
  }

  /// A colour test, or null when the word isn't about colour.
  final bool Function(String colourKey)? colours;

  /// Text that matches the word in a name or type line.
  final List<String> texts;

  bool matches(String colourKey, String text) {
    final colourTest = colours;
    if (colourTest != null && colourTest(colourKey)) return true;
    return texts.any(text.contains);
  }
}

/// [word] and its likely singular forms, so "elves" and "faeries" find Elf
/// and Faerie.
List<String> _textForms(String word) {
  final forms = {word, ?_irregular[word]};
  if (word.length > 3) {
    if (word.endsWith('ies')) {
      forms.add('${word.substring(0, word.length - 3)}y');
    }
    if (word.endsWith('s') && !word.endsWith('ss')) {
      forms.add(word.substring(0, word.length - 1));
    }
  }
  return forms.toList();
}

/// Colour letters in a fixed order, for comparing identities.
String _colourKey(String letters) {
  final set = letters.toUpperCase().split('').where('WUBRG'.contains).toSet();
  return (set.toList()..sort()).join();
}

final RegExp _monoWord = RegExp(r'^mono(white|blue|black|red|green)$');

const Map<String, String> _colourWords = {
  'white': 'W',
  'blue': 'U',
  'black': 'B',
  'red': 'R',
  'green': 'G',
};

const Map<String, int> _numbers = {
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
};

const Map<String, String> _irregular = {
  'elves': 'elf',
  'dwarves': 'dwarf',
  'wolves': 'wolf',
  'werewolves': 'werewolf',
  'mice': 'mouse',
};

const Map<String, String> _groups = {
  'azorius': 'WU',
  'dimir': 'UB',
  'rakdos': 'BR',
  'gruul': 'RG',
  'selesnya': 'GW',
  'orzhov': 'WB',
  'izzet': 'UR',
  'golgari': 'BG',
  'boros': 'RW',
  'simic': 'GU',
  'bant': 'GWU',
  'esper': 'WUB',
  'grixis': 'UBR',
  'jund': 'BRG',
  'naya': 'RGW',
  'abzan': 'WBG',
  'jeskai': 'URW',
  'sultai': 'BGU',
  'mardu': 'RWB',
  'temur': 'GUR',
  'glint': 'UBRG',
  'dune': 'BRGW',
  'ink': 'RGWU',
  'witch': 'GWUB',
  'yore': 'WUBR',
  'wubrg': 'WUBRG',
  'rainbow': 'WUBRG',
  'domain': 'WUBRG',
};
