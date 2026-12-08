import 'dart:typed_data';
import 'dart:ui';

/// Builds branching-free lightning between two points into a reusable path.
///
/// Midpoint displacement: each pass splits every segment and nudges the new
/// point sideways by a random amount that halves each pass, which gives the
/// jagged-but-directed look of an arc. The random numbers come from a
/// Park–Miller generator seeded per frame, small enough to give the same
/// numbers on phones and in browsers, so any frame can be reproduced.
class BoltBuilder {
  /// Creates a builder for bolts of 2^[depth] segments.
  BoltBuilder({this.depth = 5})
    : _xs = Float64List((1 << depth) + 1),
      _ys = Float64List((1 << depth) + 1);

  /// How many times segments are split.
  final int depth;

  final Float64List _xs;
  final Float64List _ys;
  int _state = 1;

  /// How many points a bolt has.
  int get pointCount => _xs.length;

  /// The bolt's point at [index], after [build].
  Offset pointAt(int index) => Offset(_xs[index], _ys[index]);

  /// Builds a bolt from [from] to [to] into [path], which is reset first.
  ///
  /// [spread] is how far, as a share of the bolt's length, the first split
  /// may stray sideways.
  void build(
    Path path, {
    required Offset from,
    required Offset to,
    required int seed,
    double spread = 0.28,
  }) {
    _state = (seed.abs() % 2147483646) + 1;
    final last = _xs.length - 1;
    _xs[0] = from.dx;
    _ys[0] = from.dy;
    _xs[last] = to.dx;
    _ys[last] = to.dy;
    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    var reach = spread;
    for (var step = last; step > 1; step >>= 1) {
      final half = step >> 1;
      for (var i = 0; i < last; i += step) {
        final nudge = (_next() - 0.5) * reach;
        _xs[i + half] = (_xs[i] + _xs[i + step]) / 2 - dy * nudge;
        _ys[i + half] = (_ys[i] + _ys[i + step]) / 2 + dx * nudge;
      }
      reach /= 2;
    }
    path
      ..reset()
      ..moveTo(_xs[0], _ys[0]);
    for (var i = 1; i <= last; i++) {
      path.lineTo(_xs[i], _ys[i]);
    }
  }

  double _next() {
    _state = (_state * 16807) % 2147483647;
    return _state / 2147483647;
  }
}
