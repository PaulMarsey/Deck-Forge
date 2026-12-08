import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:deckforge/features/intro/intro_bolt.dart';
import 'package:deckforge/features/intro/intro_geometry.dart';
import 'package:deckforge/features/intro/intro_scene.dart';
import 'package:deckforge/features/intro/intro_timeline.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

part 'intro_passes.dart';

/// Paints the opening: the lab slab, the card, the straps, the arm, the
/// arcs and the light.
///
/// Dumb by design: it reads the frame from [progress] and draws [scene].
/// Geometry is built once in the constructor and every paint is a field
/// that gets recoloured, so a frame allocates no paints or paths.
class IntroPainter extends CustomPainter {
  /// Creates the painter, repainting whenever [progress] ticks.
  IntroPainter({required this.scene, required this.progress})
    : _geometry = IntroGeometry(scene.seed),
      super(repaint: progress);

  /// The colours and seed.
  final IntroScene scene;

  /// The opening's progress, 0–1.
  final Animation<double> progress;

  final IntroGeometry _geometry;
  final BoltBuilder _bolt = BoltBuilder();
  final BoltBuilder _branch = BoltBuilder(depth: 3);
  final Path _boltPath = Path();
  final Path _branchPath = Path();

  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Paint _light = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..blendMode = BlendMode.plus;
  final Paint _glow = Paint()..blendMode = BlendMode.plus;
  final Paint _vignette = Paint();
  Size? _vignetteSize;

  @override
  void paint(Canvas canvas, Size size) {
    final beats = IntroBeats(progress.value);
    _fill.color = scene.floor;
    canvas.drawRect(Offset.zero & size, _fill);
    final scale = math.min(
      size.width / introCanvas.width,
      size.height / introCanvas.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - introCanvas.width * scale) / 2,
        (size.height - introCanvas.height * scale) / 2,
      )
      ..scale(scale);
    _paintSlab(canvas, beats);
    _paintCables(canvas, beats);
    _paintPulses(canvas, beats);
    _paintCard(canvas, beats);
    _paintStraps(canvas, beats);
    _paintArm(canvas, beats);
    _paintCharge(canvas, beats);
    _paintStrikes(canvas, beats);
    _paintSparks(canvas, beats);
    canvas.restore();
    _paintRoom(canvas, size, beats);
  }

  @override
  bool shouldRepaint(IntroPainter oldDelegate) =>
      oldDelegate.scene != scene || oldDelegate.progress != progress;
}
