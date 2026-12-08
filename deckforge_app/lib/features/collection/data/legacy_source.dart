import 'package:deckforge/features/collection/data/legacy_source_stub.dart'
    if (dart.library.js_interop) 'package:deckforge/features/collection/data/legacy_source_web.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the Deckforge website saved its data on this device.
///
/// The website and the Flutter web app share an address, so in a browser
/// the app can read what the website saved. Elsewhere there is nothing to
/// read.
abstract interface class LegacySource {
  /// Whether this platform can hold website data at all.
  bool get isAvailable;

  /// The website's saved JSON, or null when there is none.
  String? read();
}

/// The legacy source for this platform.
final legacySourceProvider = Provider<LegacySource>(
  (ref) => createLegacySource(),
);
