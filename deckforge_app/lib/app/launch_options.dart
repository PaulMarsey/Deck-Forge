import 'package:flutter/foundation.dart';

/// How the app was opened, read from the address on the web.
///
/// `?intro=off` skips the opening, `?intro=0.4` holds the opening at that
/// point (for screenshots), and `?demo=1` shows a sample collection that
/// isn't saved. On Android there is no address, so everything is default.
@immutable
class LaunchOptions {
  /// Creates launch options.
  const LaunchOptions({
    this.introOff = false,
    this.introFreezeAt,
    this.demo = false,
  });

  /// Options read from [uri]'s query.
  factory LaunchOptions.fromUri(Uri uri) {
    final intro = uri.queryParameters['intro'];
    final freeze = intro == null ? null : double.tryParse(intro);
    return LaunchOptions(
      introOff: intro == 'off',
      introFreezeAt: freeze?.clamp(0.0, 1.0),
      demo: uri.queryParameters['demo'] == '1',
    );
  }

  /// Whether to skip the opening.
  final bool introOff;

  /// A point on the opening's timeline to hold, or null to play it.
  final double? introFreezeAt;

  /// Whether to show the sample collection instead of the saved one.
  final bool demo;

  @override
  bool operator ==(Object other) =>
      other is LaunchOptions &&
      other.introOff == introOff &&
      other.introFreezeAt == introFreezeAt &&
      other.demo == demo;

  @override
  int get hashCode => Object.hash(introOff, introFreezeAt, demo);
}
