import 'package:material_ui/material_ui.dart';

/// Motion tokens: how long each kind of movement takes and how it eases.
///
/// Durations are roles, not numbers in feature code. Every animation goes
/// through [resolveMotion], which drops to zero when the phone asks for
/// less motion.
@immutable
class LabMotion extends ThemeExtension<LabMotion> {
  /// Creates motion tokens.
  const LabMotion({
    required this.press,
    required this.short,
    required this.medium,
    required this.intro,
    required this.introExit,
    required this.introHold,
    required this.enter,
    required this.exit,
  });

  /// The standard timings.
  static const LabMotion standard = LabMotion(
    press: Duration(milliseconds: 90),
    short: Duration(milliseconds: 160),
    medium: Duration(milliseconds: 260),
    intro: Duration(milliseconds: 3600),
    introExit: Duration(milliseconds: 320),
    introHold: Duration(milliseconds: 700),
    enter: Curves.easeOutCubic,
    exit: Curves.easeInCubic,
  );

  /// A press acknowledgment.
  final Duration press;

  /// A small state change.
  final Duration short;

  /// A larger change, such as a panel opening.
  final Duration medium;

  /// The whole opening sequence.
  final Duration intro;

  /// The opening fading out to the app.
  final Duration introExit;

  /// How long the finished frame shows when motion is reduced.
  final Duration introHold;

  /// Curve for things arriving.
  final Curve enter;

  /// Curve for things leaving.
  final Curve exit;

  /// The tokens for [context]. Asserts if the theme was built without them.
  static LabMotion of(BuildContext context) {
    final motion = Theme.of(context).extension<LabMotion>();
    assert(motion != null, 'LabMotion missing: use LabThemes.');
    return motion!;
  }

  @override
  LabMotion copyWith({
    Duration? press,
    Duration? short,
    Duration? medium,
    Duration? intro,
    Duration? introExit,
    Duration? introHold,
    Curve? enter,
    Curve? exit,
  }) {
    return LabMotion(
      press: press ?? this.press,
      short: short ?? this.short,
      medium: medium ?? this.medium,
      intro: intro ?? this.intro,
      introExit: introExit ?? this.introExit,
      introHold: introHold ?? this.introHold,
      enter: enter ?? this.enter,
      exit: exit ?? this.exit,
    );
  }

  // Motion tokens don't interpolate: the app never animates between themes,
  // so this snaps at the halfway point on purpose.
  @override
  LabMotion lerp(ThemeExtension<LabMotion>? other, double t) {
    if (other is! LabMotion) return this;
    return t < 0.5 ? this : other;
  }
}

/// [full], or zero when the phone asks for less motion.
Duration resolveMotion(BuildContext context, Duration full) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : full;
