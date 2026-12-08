import 'dart:math' as math;
import 'dart:ui';

import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_mana.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const c = LabColors.night;
  final textPairs = <String, (Color, Color)>{
    'text on floor': (c.onFloor, c.floor),
    'muted text on floor': (c.onFloorMuted, c.floor),
    'text on console': (c.onFloor, c.console),
    'muted text on console': (c.onFloorMuted, c.console),
    'lit text on console': (c.glowCore, c.console),
    'text on slab': (c.onSlab, c.slab),
    'muted text on slab': (c.onSlabMuted, c.slab),
    'links on slab': (c.glowOnSlab, c.slab),
    'danger on slab': (c.dangerOnSlab, c.slab),
    'warning on slab': (c.warningOnSlab, c.slab),
    'success on slab': (c.successOnSlab, c.slab),
    'text in a slab field': (c.onSlab, c.slabWell),
  };

  for (final MapEntry(key: name, value: (fg, bg)) in textPairs.entries) {
    test('$name meets WCAG AA for body text', () {
      expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5));
    });
  }

  test('glow lamps stand out from the floor for UI parts', () {
    expect(_contrast(c.glow, c.floor), greaterThanOrEqualTo(3));
    expect(_contrast(c.danger, c.floor), greaterThanOrEqualTo(3));
    expect(_contrast(c.warning, c.floor), greaterThanOrEqualTo(3));
  });

  test('every mana pip letter reads on its pip', () {
    const mana = LabMana.standard;
    for (final letter in const ['W', 'U', 'B', 'R', 'G', 'C']) {
      expect(
        _contrast(mana.inkOn(letter), mana.fill(letter)),
        greaterThanOrEqualTo(4.5),
        reason: letter,
      );
    }
  });
}
