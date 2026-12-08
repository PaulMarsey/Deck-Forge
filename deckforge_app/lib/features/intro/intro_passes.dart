part of 'intro_painter.dart';

/// Where the arm is, as an offset from its lowered position.
Offset _armOffset(IntroBeats beats) =>
    Offset((1 - beats.arm) * 70, (1 - beats.arm) * -300);

/// Where the card is, as an offset from its resting place.
Offset _cardOffset(IntroBeats beats) => Offset(0, (1 - beats.card) * 520);

extension on IntroPainter {
  void _paintSlab(Canvas canvas, IntroBeats beats) {
    if (beats.slab <= 0) return;
    final slab = IntroGeometry.slab;
    _fill.color = scene.shadow.withValues(alpha: 0.5 * beats.slab);
    canvas.drawRRect(slab.shift(const Offset(6, 10)), _fill);
    _fill.color = Color.lerp(scene.floor, scene.slab, beats.slab)!;
    canvas
      ..drawRRect(slab, _fill)
      ..save()
      ..clipRRect(slab);
    _fill.color = scene.slabShade.withValues(alpha: 0.45 * beats.slab);
    final shade = slab.outerRect;
    canvas.drawRect(
      Rect.fromLTRB(
        shade.left,
        shade.top + shade.height * 0.68,
        shade.right,
        shade.bottom,
      ),
      _fill,
    );
    _stroke
      ..color = scene.onSlabMuted.withValues(alpha: 0.16 * beats.slab)
      ..strokeWidth = 0.8;
    canvas
      ..drawPath(_geometry.scratches, _stroke)
      ..restore();
    _fill.color = scene.rim.withValues(alpha: beats.slab);
    final rect = slab.outerRect.deflate(10);
    canvas
      ..drawCircle(rect.topLeft, 3, _fill)
      ..drawCircle(rect.topRight, 3, _fill)
      ..drawCircle(rect.bottomLeft, 3, _fill)
      ..drawCircle(rect.bottomRight, 3, _fill);
  }

  void _paintCables(Canvas canvas, IntroBeats beats) {
    if (beats.slab <= 0) return;
    var blueIndex = 0;
    for (final cable in _geometry.cables) {
      if (!cable.blue) {
        _stroke
          ..color = scene.strap
          ..strokeWidth = 6;
        canvas.drawPath(cable.path, _stroke);
        _stroke
          ..color = scene.rim.withValues(alpha: 0.25)
          ..strokeWidth = 1.2;
        canvas.drawPath(cable.path, _stroke);
        _paintPlug(canvas, cable, 0);
        continue;
      }
      _stroke
        ..color = scene.cable
        ..strokeWidth = 3.8;
      canvas.drawPath(cable.path, _stroke);
      final charged = _pulseAt(beats, blueIndex++);
      if (charged > 0) {
        _light
          ..color = scene.glow.withValues(
            alpha: 0.35 * math.min(1, charged * 1.5),
          )
          ..strokeWidth = 2;
        canvas.drawPath(cable.path, _light);
      }
      _paintPlug(canvas, cable, charged);
    }
  }

  /// The plug at a cable's end, lit once a pulse has reached it.
  void _paintPlug(Canvas canvas, IntroCable cable, double charged) {
    canvas
      ..save()
      ..translate(cable.end.dx, cable.end.dy)
      ..rotate(cable.angle);
    _fill.color = scene.steel;
    canvas.drawRRect(IntroGeometry.plug, _fill);
    _stroke
      ..color = scene.rim
      ..strokeWidth = 1;
    canvas
      ..drawRRect(IntroGeometry.plug, _stroke)
      ..drawLine(const Offset(-5, -4.5), const Offset(-5, 4.5), _stroke);
    if (charged >= 1) {
      _glow.color = scene.glow.withValues(alpha: 0.6);
      canvas.drawCircle(Offset.zero, 6, _glow);
    }
    canvas.restore();
  }

  double _pulseAt(IntroBeats beats, int index) =>
      ((beats.pulse - index * 0.1) / 0.7).clamp(0.0, 1.0);

  void _paintPulses(Canvas canvas, IntroBeats beats) {
    var blueIndex = 0;
    for (final cable in _geometry.cables) {
      if (!cable.blue) continue;
      final p = _pulseAt(beats, blueIndex++);
      if (p <= 0 || p >= 1) continue;
      final head = (p * (cable.points.length - 1)).floor();
      for (var i = math.max(1, head - 8); i <= head; i++) {
        final fade = 1 - (head - i) / 9;
        _light
          ..color = scene.glow.withValues(alpha: 0.25 * fade)
          ..strokeWidth = 9;
        canvas.drawLine(cable.points[i - 1], cable.points[i], _light);
        _light
          ..color = scene.glowCore.withValues(alpha: 0.9 * fade)
          ..strokeWidth = 2.5;
        canvas.drawLine(cable.points[i - 1], cable.points[i], _light);
      }
    }
  }

  void _paintCard(Canvas canvas, IntroBeats beats) {
    if (beats.card <= 0) return;
    canvas
      ..save()
      ..translate(
        IntroGeometry.cardCentre.dx + _cardOffset(beats).dx,
        IntroGeometry.cardCentre.dy + _cardOffset(beats).dy,
      )
      ..rotate((1 - beats.card) * -0.35);
    final card = IntroGeometry.card;
    _fill.color = scene.shadow;
    canvas.drawRRect(card.shift(const Offset(4, 7)), _fill);
    _fill.color = scene.cardFace;
    canvas.drawRRect(card, _fill);
    _stroke
      ..color = scene.rim
      ..strokeWidth = 1.5;
    canvas.drawRRect(card, _stroke);
    _stroke
      ..color = scene.cable.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    canvas.drawRRect(IntroGeometry.cardFrame, _stroke);
    _paintMarkAndScan(canvas, beats);
    canvas.restore();
  }

  void _paintMarkAndScan(Canvas canvas, IntroBeats beats) {
    final card = IntroGeometry.card;
    final scanY = card.top + card.height * beats.scan;
    if (beats.mark > 0) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(card.left, card.top, card.right, scanY));
      _light
        ..color = scene.glow.withValues(alpha: 0.3 * beats.mark)
        ..strokeWidth = 6;
      canvas.drawPath(_geometry.mark, _light);
      _light
        ..color = scene.glowCore.withValues(alpha: beats.mark)
        ..strokeWidth = 1.8;
      canvas
        ..drawPath(_geometry.mark, _light)
        ..restore();
    }
    if (beats.scan <= 0 || beats.scan >= 1) return;
    canvas
      ..save()
      ..clipRRect(card);
    _glow.color = scene.glow.withValues(alpha: 0.12);
    canvas.drawRect(
      Rect.fromLTRB(card.left, scanY - 26, card.right, scanY),
      _glow,
    );
    _glow.color = scene.glow.withValues(alpha: 0.35);
    canvas.drawRect(
      Rect.fromLTRB(card.left, scanY - 5, card.right, scanY),
      _glow,
    );
    _light
      ..color = scene.glowCore
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(Offset(card.left, scanY), Offset(card.right, scanY), _light)
      ..restore();
  }

  void _paintStraps(Canvas canvas, IntroBeats beats) {
    if (beats.straps <= 0) return;
    const left = IntroGeometry.strapLeft;
    const right = IntroGeometry.strapRight;
    const half = IntroGeometry.strapHeight / 2;
    // Each strap feeds out from behind the slab's left edge. It's drawn
    // longer than it shows, so the overshoot as it cinches leaves no gap.
    final shift = (1 - beats.straps) * (left - right);
    for (final y in IntroGeometry.strapRows) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(left, y - half - 1, right, y + half + 6));
      _fill.color = scene.shadow;
      canvas.drawRect(
        Rect.fromLTRB(left - right, y - half + 4, right + shift, y + half + 4),
        _fill,
      );
      _fill.color = scene.strap;
      canvas.drawRect(
        Rect.fromLTRB(left - right, y - half, right + shift, y + half),
        _fill,
      );
      _stroke
        ..color = scene.rim.withValues(alpha: 0.55)
        ..strokeWidth = 1;
      canvas
        ..save()
        ..translate(left + shift, y)
        ..drawPath(_geometry.stitches, _stroke)
        ..restore();
      _paintBuckle(canvas, Offset(270 + shift, y));
      canvas.restore();
      // Where the strap wraps round the slab's edges, it turns into shadow.
      _fill.color = scene.shadow;
      canvas.drawRect(Rect.fromLTRB(left, y - half, left + 5, y + half), _fill);
      if (shift > -5) {
        canvas.drawRect(
          Rect.fromLTRB(right - 5, y - half, right, y + half),
          _fill,
        );
      }
    }
  }

  void _paintBuckle(Canvas canvas, Offset centre) {
    final buckle = RRect.fromRectAndRadius(
      Rect.fromCenter(center: centre, width: 24, height: 30),
      const Radius.circular(4),
    );
    _fill.color = scene.steel;
    canvas.drawRRect(buckle, _fill);
    _stroke
      ..color = scene.rim
      ..strokeWidth = 1.5;
    canvas.drawRRect(buckle, _stroke);
    _fill.color = scene.floor;
    canvas.drawRect(
      Rect.fromCenter(center: centre, width: 10, height: 16),
      _fill,
    );
  }

  void _paintArm(Canvas canvas, IntroBeats beats) {
    if (beats.arm <= 0) return;
    final offset = _armOffset(beats);
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _fill.color = scene.steel;
    canvas.drawPath(_geometry.armBeam, _fill);
    _stroke
      ..color = scene.rim
      ..strokeWidth = 1.5;
    canvas
      ..drawPath(_geometry.armBeam, _stroke)
      ..drawCircle(IntroGeometry.armJoint, 18, _fill)
      ..drawCircle(IntroGeometry.armJoint, 18, _stroke)
      ..drawRRect(_geometry.armHead, _fill)
      ..drawRRect(_geometry.armHead, _stroke);
    _fill.color = scene.rim;
    canvas.drawPath(_geometry.prongs, _fill);
    final head = _geometry.armHead;
    _light
      ..color = scene.glow.withValues(alpha: 0.35 + 0.65 * beats.charge)
      ..strokeWidth = 2.5;
    canvas
      ..drawLine(
        Offset(head.left + 8, head.top + 12),
        Offset(head.right - 8, head.top + 12),
        _light,
      )
      ..restore();
  }

  void _paintCharge(Canvas canvas, IntroBeats beats) {
    final charge = beats.striking ? 1.0 : beats.charge;
    if (charge <= 0 || beats.t > 0.84) return;
    final offset = _armOffset(beats);
    for (final tip in IntroGeometry.tips) {
      final at = tip + offset;
      for (var ring = 4; ring >= 1; ring--) {
        _glow.color = scene.glow.withValues(
          alpha: 0.10 * charge * (5 - ring) / 4,
        );
        canvas.drawCircle(at, 3 + ring * 5 * charge, _glow);
      }
      _glow.color = scene.glowCore.withValues(alpha: charge);
      canvas.drawCircle(at, 2.5, _glow);
    }
    if (beats.striking) return;
    final centre = IntroGeometry.tips[1] + offset;
    for (var i = 0; i < IntroGeometry.orbitCount; i++) {
      final travel = (_geometry.orbitPhase[i] + charge * 2) % 1;
      final radius = 64 * (1 - travel) + 4;
      final angle = _geometry.orbitAngle[i] + travel * 2;
      _glow.color = scene.glowCore.withValues(alpha: charge * travel);
      canvas.drawCircle(
        centre + Offset(math.cos(angle) * radius, math.sin(angle) * radius),
        1.5,
        _glow,
      );
    }
  }

  void _paintStrikes(Canvas canvas, IntroBeats beats) {
    if (!beats.striking) return;
    final offset = _armOffset(beats);
    for (var i = 0; i < IntroGeometry.tips.length; i++) {
      if ((beats.frame + i) % 4 == 3) continue;
      final target = IntroGeometry.targets[i];
      _bolt.build(
        _boltPath,
        from: IntroGeometry.tips[i] + offset,
        to: target,
        seed: beats.frame * 31 + i * 7 + scene.seed,
      );
      _drawArc(canvas, _boltPath, heavy: true);
      final fork = _bolt.pointAt(_bolt.pointCount ~/ 2);
      _branch.build(
        _branchPath,
        from: fork,
        to: fork + Offset(i.isEven ? -24 : 24, 22),
        seed: beats.frame * 17 + i * 3 + scene.seed,
        spread: 0.4,
      );
      _drawArc(canvas, _branchPath, heavy: false);
      for (var ring = 3; ring >= 1; ring--) {
        _glow.color = scene.glow.withValues(alpha: 0.14 * (4 - ring));
        canvas.drawCircle(target, ring * 6, _glow);
      }
    }
  }

  void _drawArc(Canvas canvas, Path path, {required bool heavy}) {
    if (heavy) {
      _light
        ..color = scene.glow.withValues(alpha: 0.18)
        ..strokeWidth = 10;
      canvas.drawPath(path, _light);
    }
    _light
      ..color = scene.glow.withValues(alpha: 0.55)
      ..strokeWidth = heavy ? 3.5 : 2;
    canvas.drawPath(path, _light);
    _light
      ..color = scene.glowCore.withValues(alpha: 0.95)
      ..strokeWidth = heavy ? 1.5 : 1;
    canvas.drawPath(path, _light);
  }

  void _paintSparks(Canvas canvas, IntroBeats beats) {
    const gravity = 420.0;
    const life = 0.5;
    for (var i = 0; i < IntroGeometry.sparkCount; i++) {
      final age = (beats.t - (0.62 + (i % 4) * 0.035)) * 3.6;
      if (age <= 0 || age > life) continue;
      final origin = IntroGeometry.targets[i % IntroGeometry.targets.length];
      final speed = _geometry.sparkSpeed[i];
      final vx = math.cos(_geometry.sparkAngle[i]) * speed;
      final vy = math.sin(_geometry.sparkAngle[i]) * speed + gravity * age;
      final dy =
          math.sin(_geometry.sparkAngle[i]) * speed * age +
          gravity * age * age / 2;
      final at = origin + Offset(vx * age, dy);
      final length = math.sqrt(vx * vx + vy * vy);
      _light
        ..color = scene.glowCore.withValues(alpha: 1 - age / life)
        ..strokeWidth = 1.6;
      canvas.drawLine(at - Offset(vx, vy) * (7 / length), at, _light);
    }
  }

  void _paintRoom(Canvas canvas, Size size, IntroBeats beats) {
    final room = Offset.zero & size;
    if (beats.lights < 1) {
      _fill.color = scene.floor.withValues(alpha: (1 - beats.lights) * 0.94);
      canvas.drawRect(room, _fill);
    }
    if (beats.flash > 0) {
      _glow.color = scene.glowCore.withValues(alpha: 0.45 * beats.flash);
      canvas.drawRect(room, _glow);
    }
    if (_vignetteSize != size) {
      _vignetteSize = size;
      _vignette.shader = ui.Gradient.radial(
        room.center,
        size.longestSide * 0.75,
        [scene.floor.withValues(alpha: 0), scene.floor.withValues(alpha: 0.85)],
        const [0.55, 1],
      );
    }
    canvas.drawRect(room, _vignette);
  }
}
