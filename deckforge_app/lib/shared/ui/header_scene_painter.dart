import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/rendering.dart';

/// Everything the header scene needs: colours snapshotted from the theme
/// and which side is the trailing edge.
@immutable
class HeaderScene {
  /// Creates a scene.
  const HeaderScene({
    required this.cable,
    required this.strap,
    required this.steel,
    required this.rim,
    required this.glow,
    required this.glowCore,
    required this.rtl,
  });

  /// Blue cable tubes.
  final Color cable;

  /// Dark cables.
  final Color strap;

  /// The emitter unit's body.
  final Color steel;

  /// The emitter unit's rim.
  final Color rim;

  /// The emitter lamps' glow.
  final Color glow;

  /// The emitter lamps' hot centres.
  final Color glowCore;

  /// Whether the trailing edge is on the left.
  final bool rtl;

  @override
  bool operator ==(Object other) =>
      other is HeaderScene &&
      other.cable == cable &&
      other.strap == strap &&
      other.steel == steel &&
      other.rim == rim &&
      other.glow == glow &&
      other.glowCore == glowCore &&
      other.rtl == rtl;

  @override
  int get hashCode =>
      Object.hash(cable, strap, steel, rim, glow, glowCore, rtl);
}

/// Paints the header's quiet lab corner: cables running in from the edge to
/// a small emitter unit with three lit lamps. Decorative and still.
class HeaderScenePainter extends CustomPainter {
  /// Creates the painter for [scene].
  HeaderScenePainter(this.scene);

  /// What to paint.
  final HeaderScene scene;

  final Paint _darkCable = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  final Paint _blueCable = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round;
  final Paint _fill = Paint();
  final Paint _rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _glow = Paint()..blendMode = BlendMode.plus;
  final Path _path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (scene.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final w = size.width;
    final h = size.height;
    final unitX = w - 132;
    _darkCable.color = scene.strap;
    _cable(
      canvas,
      Offset(w + 8, h * 0.9),
      Offset(unitX + 40, h * 0.62),
      _darkCable,
    );
    _cable(
      canvas,
      Offset(w + 8, h * 0.2),
      Offset(unitX + 52, h * 0.38),
      _darkCable,
    );
    _blueCable.color = scene.cable;
    _cable(
      canvas,
      Offset(w + 8, h * 0.55),
      Offset(unitX + 46, h * 0.5),
      _blueCable,
    );
    final unit = RRect.fromRectAndRadius(
      Rect.fromLTWH(unitX, h * 0.24, 52, h * 0.52),
      const Radius.circular(5),
    );
    _fill.color = scene.steel;
    canvas.drawRRect(unit, _fill);
    _rim.color = scene.rim;
    canvas.drawRRect(unit, _rim);
    for (var i = 0; i < 3; i++) {
      final lamp = Offset(unitX + 12 + i * 14, h * 0.5);
      for (var ring = 3; ring >= 1; ring--) {
        _glow.color = scene.glow.withValues(alpha: 0.10 * (4 - ring));
        canvas.drawCircle(lamp, 2.5 + ring * 3, _glow);
      }
      _fill.color = scene.glowCore;
      canvas.drawCircle(lamp, 2.5, _fill);
    }
    canvas.restore();
  }

  void _cable(Canvas canvas, Offset from, Offset to, Paint paint) {
    _path
      ..reset()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(
        from.dx - 40,
        from.dy,
        to.dx + 50,
        to.dy,
        to.dx,
        to.dy,
      );
    canvas.drawPath(_path, paint);
  }

  @override
  bool shouldRepaint(HeaderScenePainter oldDelegate) =>
      oldDelegate.scene != scene;
}
