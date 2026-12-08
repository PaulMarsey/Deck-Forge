import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Where each beat of the opening is at a point [t] on its 0–1 timeline.
///
/// The sequence: the overhead lights flicker on over the slab, a card slides
/// onto it, straps cinch across, the arm lowers and charges, arcs strike the
/// card while pulses run up the cables, a scan line sweeps the card to
/// reveal its mark, and the name powers on. Every value is 0–1 and pure, so
/// any frame can be reproduced exactly.
@immutable
class IntroBeats {
  /// The beats at [t], clamped to 0–1.
  IntroBeats(double t) : t = t.clamp(0.0, 1.0);

  /// Progress through the whole opening.
  final double t;

  /// Brightness of the overhead lights, flickering on near the start.
  double get lights {
    if (t < 0.025) return 0;
    if (t < 0.05) return 0.85;
    if (t < 0.07) return 0.12;
    if (t < 0.10) return 1;
    if (t < 0.115) return 0.4;
    return 1;
  }

  /// The slab coming up out of the dark.
  double get slab => easeOutCubic(span(0.03, 0.16));

  /// The card sliding onto the slab.
  double get card => easeOutCubic(span(0.14, 0.32));

  /// The straps cinching across, overshooting a touch.
  double get straps => easeOutBack(span(0.30, 0.42));

  /// The arm lowering into place.
  double get arm => easeInOutCubic(span(0.36, 0.52));

  /// Charge building in the emitters.
  double get charge => span(0.48, 0.64);

  /// Whether arcs are striking the card.
  bool get striking => t >= 0.62 && t < 0.80;

  /// Progress through the strike.
  double get strike => span(0.62, 0.80);

  /// The flash when the first arc lands, fading fast.
  double get flash => t < 0.62 ? 0 : 1 - easeOutCubic(span(0.62, 0.72));

  /// Pulses running up the blue cables into the card.
  double get pulse => span(0.58, 0.86);

  /// The scan line sweeping down the card.
  double get scan => easeInOutCubic(span(0.76, 0.90));

  /// The card's mark appearing behind the scan line.
  double get mark => span(0.80, 0.92);

  /// The name's brightness as it flickers on.
  double get title {
    final x = span(0.86, 0.98);
    if (x <= 0) return 0;
    if (x < 0.15) return 0.7;
    if (x < 0.25) return 0.1;
    if (x < 0.40) return 0.9;
    if (x < 0.48) return 0.35;
    return 1;
  }

  /// A frame number for seeding the arcs' jitter: about 60 steps a second
  /// over the standard opening length.
  int get frame => (t * 216).floor();

  /// Progress from [start] to [end], clamped to 0–1.
  double span(double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  /// Fast start, gentle stop.
  static double easeOutCubic(double x) => 1 - math.pow(1 - x, 3).toDouble();

  /// Gentle start and stop.
  static double easeInOutCubic(double x) => x < 0.5
      ? 4 * x * x * x
      : 1 - math.pow(-2 * x + 2, 3).toDouble() / 2;

  /// Overshoots past 1, then settles.
  static double easeOutBack(double x) {
    const c1 = 1.70158;
    const c3 = c1 + 1;
    return 1 + c3 * math.pow(x - 1, 3) + c1 * math.pow(x - 1, 2);
  }
}
