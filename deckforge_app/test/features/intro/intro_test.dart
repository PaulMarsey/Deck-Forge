import 'dart:ui' as ui;

import 'package:deckforge/features/intro/intro_bolt.dart';
import 'package:deckforge/features/intro/intro_geometry.dart';
import 'package:deckforge/features/intro/intro_painter.dart';
import 'package:deckforge/features/intro/intro_scene.dart';
import 'package:deckforge/features/intro/intro_timeline.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IntroBeats', () {
    test('every beat stays within 0 and 1 across the timeline', () {
      for (var i = 0; i <= 400; i++) {
        final beats = IntroBeats(i / 400);
        for (final value in [
          beats.lights,
          beats.slab,
          beats.card,
          beats.arm,
          beats.charge,
          beats.strike,
          beats.flash,
          beats.pulse,
          beats.scan,
          beats.mark,
          beats.title,
        ]) {
          expect(value, inInclusiveRange(0, 1));
        }
        expect(beats.straps, inInclusiveRange(0, 1.2));
      }
    });

    test('starts dark and ends fully lit with the name on', () {
      expect(IntroBeats(0).lights, 0);
      expect(IntroBeats(0).title, 0);
      expect(IntroBeats(1).lights, 1);
      expect(IntroBeats(1).title, 1);
      expect(IntroBeats(1).striking, isFalse);
    });

    test('clamps times outside the timeline', () {
      expect(IntroBeats(-1).t, 0);
      expect(IntroBeats(2).t, 1);
    });
  });

  group('IntroGeometry', () {
    final geometry = IntroGeometry(7);
    final card = IntroGeometry.card.outerRect.shift(IntroGeometry.cardCentre);

    bool leavesAnyScreen(ui.Rect bounds) =>
        bounds.left < -400 ||
        bounds.top < -400 ||
        bounds.right > introCanvas.width + 400 ||
        bounds.bottom > introCanvas.height + 400;

    test('every cable plugs into the edge of the resting card', () {
      for (final cable in geometry.cables) {
        final end = cable.end;
        final onSide =
            (end.dx - card.left).abs() < 0.5 ||
            (end.dx - card.right).abs() < 0.5;
        final onTopOrBottom =
            (end.dy - card.top).abs() < 0.5 ||
            (end.dy - card.bottom).abs() < 0.5;
        expect(onSide || onTopOrBottom, isTrue, reason: '$end');
        expect(card.inflate(0.5).contains(end), isTrue, reason: '$end');
      }
    });

    test('cables and the arm run off the screen, never ending in view', () {
      for (final cable in geometry.cables) {
        expect(leavesAnyScreen(cable.path.getBounds()), isTrue);
      }
      expect(leavesAnyScreen(geometry.armBeam.getBounds()), isTrue);
    });
  });

  group('BoltBuilder', () {
    test('the same seed gives the same arc', () {
      final a = BoltBuilder();
      final b = BoltBuilder();
      final pathA = ui.Path();
      final pathB = ui.Path();
      const from = ui.Offset(10, 10);
      const to = ui.Offset(200, 300);
      a.build(pathA, from: from, to: to, seed: 42);
      b.build(pathB, from: from, to: to, seed: 42);
      for (var i = 0; i < a.pointCount; i++) {
        expect(a.pointAt(i), b.pointAt(i));
      }
      expect(a.pointAt(0), from);
      expect(a.pointAt(a.pointCount - 1), to);
    });
  });

  group('IntroPainter', () {
    test('paints every stage at phone and desktop sizes', () {
      for (final size in const [ui.Size(390, 844), ui.Size(1280, 800)]) {
        for (var i = 0; i <= 50; i++) {
          final painter = IntroPainter(
            scene: IntroScene.from(LabColors.night),
            progress: AlwaysStoppedAnimation<double>(i / 50),
          );
          final recorder = ui.PictureRecorder();
          painter.paint(ui.Canvas(recorder), size);
          recorder.endRecording().dispose();
        }
      }
    });
  });
}
