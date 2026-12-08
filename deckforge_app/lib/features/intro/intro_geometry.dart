import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// The logical canvas the opening is drawn in, scaled to fit the screen.
const Size introCanvas = Size(360, 640);

/// A cable in the opening: its path and evenly spaced points along it, for
/// running a pulse up it without building paths per frame.
class IntroCable {
  /// Creates a cable.
  IntroCable({
    required this.path,
    required this.points,
    required this.blue,
    required this.end,
    required this.angle,
  });

  /// The cable's path, which starts far enough out to leave any screen.
  final Path path;

  /// Points along its visible curve, ending where it plugs into the card.
  final List<Offset> points;

  /// Whether it's a blue tube (carries pulses) rather than a dark cable.
  final bool blue;

  /// Where it plugs into the card's edge.
  final Offset end;

  /// The direction it runs into the card, in radians.
  final double angle;
}

/// The opening's fixed geometry in logical units, built once per painter.
///
/// Nothing here changes per frame: the painter moves and lights these
/// shapes, it never rebuilds them.
class IntroGeometry {
  /// Builds the geometry, with scratches and sparks drawn from [seed].
  IntroGeometry(int seed) {
    final random = math.Random(seed);
    _buildScratches(random);
    _buildCables();
    _buildArm();
    _buildMark();
    _buildStitches();
    for (var i = 0; i < sparkCount; i++) {
      sparkAngle[i] = -math.pi * (0.1 + 0.8 * random.nextDouble());
      sparkSpeed[i] = 90 + 160 * random.nextDouble();
    }
    for (var i = 0; i < orbitCount; i++) {
      orbitAngle[i] = 2 * math.pi * random.nextDouble();
      orbitPhase[i] = random.nextDouble();
    }
  }

  /// The slab.
  static final RRect slab = RRect.fromRectAndRadius(
    const Rect.fromLTWH(36, 96, 288, 476),
    const Radius.circular(10),
  );

  /// Where the card comes to rest.
  static const Offset cardCentre = Offset(180, 334);

  /// The card, drawn around its own centre.
  static final RRect card = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: 150, height: 210),
    const Radius.circular(8),
  );

  /// The card's inner frame.
  static final RRect cardFrame = card.deflate(8);

  /// The heights the two straps cross the slab at.
  static const List<double> strapRows = [262, 412];

  /// Where a strap starts: wrapped round the slab's left edge.
  static const double strapLeft = 31;

  /// Where a strap ends: wrapped round the slab's right edge.
  static const double strapRight = 329;

  /// A strap's thickness.
  static const double strapHeight = 20;

  /// Where the emitter tips sit once the arm is down.
  static const List<Offset> tips = [
    Offset(198, 214),
    Offset(214, 222),
    Offset(230, 214),
  ];

  /// Where each emitter's arc strikes the card.
  static const List<Offset> targets = [
    Offset(150, 288),
    Offset(182, 318),
    Offset(212, 292),
  ];

  /// A cable's plug, drawn along the positive x axis up to its tip at the
  /// origin.
  static final RRect plug = RRect.fromRectAndRadius(
    const Rect.fromLTRB(-13, -4.5, 1, 4.5),
    const Radius.circular(2),
  );

  /// How many sparks fly from the strikes.
  static const int sparkCount = 28;

  /// How many motes spiral into the emitters as they charge.
  static const int orbitCount = 18;

  /// Thin scratches on the slab.
  final Path scratches = Path();

  /// Cables, dark ones first.
  final List<IntroCable> cables = [];

  /// The arm's beam, running up off the top of the screen.
  final Path armBeam = Path();

  /// The emitter head.
  final RRect armHead = RRect.fromRectAndRadius(
    const Rect.fromLTRB(190, 166, 254, 204),
    const Radius.circular(6),
  );

  /// The arm's elbow joint.
  static const Offset armJoint = Offset(244, 168);

  /// The three prongs from the head down to the tips.
  final Path prongs = Path();

  /// The card's mark: a hexagon struck through with a bolt.
  final Path mark = Path();

  /// Stitching along a strap, drawn at the strap's own origin.
  final Path stitches = Path();

  /// Each spark's launch angle.
  final Float64List sparkAngle = Float64List(sparkCount);

  /// Each spark's launch speed, in logical units a second.
  final Float64List sparkSpeed = Float64List(sparkCount);

  /// Each charging mote's angle around the emitters.
  final Float64List orbitAngle = Float64List(orbitCount);

  /// Each charging mote's head start.
  final Float64List orbitPhase = Float64List(orbitCount);

  void _buildScratches(math.Random random) {
    final area = slab.outerRect.deflate(14);
    for (var i = 0; i < 36; i++) {
      final start = Offset(
        area.left + area.width * random.nextDouble(),
        area.top + area.height * random.nextDouble(),
      );
      final angle = (random.nextDouble() - 0.5) * 0.8;
      final length = 8 + 32 * random.nextDouble();
      scratches
        ..moveTo(start.dx, start.dy)
        ..lineTo(
          start.dx + math.cos(angle) * length,
          start.dy + math.sin(angle) * length,
        );
    }
  }

  void _buildCables() {
    const specs = <(Offset, Offset, Offset, Offset, bool)>[
      (
        Offset(-20, 470),
        Offset(50, 520),
        Offset(110, 476),
        Offset(140, 439),
        false,
      ),
      (
        Offset(380, 140),
        Offset(330, 190),
        Offset(300, 290),
        Offset(255, 300),
        false,
      ),
      (
        Offset(196, 680),
        Offset(204, 610),
        Offset(232, 520),
        Offset(226, 439),
        false,
      ),
      (
        Offset(-20, 236),
        Offset(40, 262),
        Offset(64, 300),
        Offset(105, 300),
        true,
      ),
      (
        Offset(380, 516),
        Offset(330, 470),
        Offset(300, 424),
        Offset(255, 384),
        true,
      ),
      (
        Offset(60, -20),
        Offset(70, 70),
        Offset(120, 150),
        Offset(138, 229),
        true,
      ),
    ];
    for (final (a, b, c, d, blue) in specs) {
      // A straight lead runs back from the curve's start, so the cable
      // leaves the screen whatever shape the screen is.
      final heading = b - a;
      final from = a - heading / heading.distance * 1200;
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(a.dx, a.dy)
        ..cubicTo(b.dx, b.dy, c.dx, c.dy, d.dx, d.dy);
      cables.add(
        IntroCable(
          path: path,
          points: _sample(a, b, c, d, 40),
          blue: blue,
          end: d,
          angle: (d - c).direction,
        ),
      );
    }
  }

  void _buildArm() {
    // The beam runs far past the top of the screen, whatever its shape.
    const heading = Offset(430, -170);
    final along = heading - armJoint;
    final unit = along / along.distance;
    final far = armJoint + unit * 1400;
    final side = Offset(unit.dy, -unit.dx) * 15;
    final corners = [armJoint + side, far + side, far - side, armJoint - side];
    armBeam.addPolygon(corners, true);
    for (final tip in tips) {
      prongs.addPolygon([
        Offset(tip.dx - 5, armHead.bottom),
        Offset(tip.dx + 5, armHead.bottom),
        Offset(tip.dx + 1.5, tip.dy),
        Offset(tip.dx - 1.5, tip.dy),
      ], true);
    }
  }

  void _buildMark() {
    final hexagon = [
      for (var k = 0; k < 6; k++)
        Offset(
          math.cos(-math.pi / 2 + k * math.pi / 3) * 38,
          math.sin(-math.pi / 2 + k * math.pi / 3) * 38,
        ),
    ];
    mark
      ..addPolygon(hexagon, true)
      ..moveTo(-7, -26)
      ..lineTo(9, -4)
      ..lineTo(-3, -1)
      ..lineTo(11, 26)
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: 52));
  }

  void _buildStitches() {
    for (var x = 8.0; x < strapRight - strapLeft - 14; x += 9) {
      stitches
        ..moveTo(x, -6.5)
        ..lineTo(x + 5, -6.5)
        ..moveTo(x, 6.5)
        ..lineTo(x + 5, 6.5);
    }
  }

  static List<Offset> _sample(Offset a, Offset b, Offset c, Offset d, int n) {
    return [for (var i = 0; i < n; i++) _cubic(a, b, c, d, i / (n - 1))];
  }

  static Offset _cubic(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * u * u * t) +
        c * (3 * u * t * t) +
        d * (t * t * t);
  }
}
