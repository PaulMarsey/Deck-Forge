import 'package:deckforge/features/collection/data/legacy_source.dart';
import 'package:web/web.dart' as web;

/// The legacy source in a browser: the website's saved data, if any.
LegacySource createLegacySource() => const _BrowserLegacySource();

/// The key the Deckforge website saves under.
const String _websiteKey = 'deckforge.v1';

class _BrowserLegacySource implements LegacySource {
  const _BrowserLegacySource();

  @override
  bool get isAvailable => true;

  @override
  String? read() => web.window.localStorage.getItem(_websiteKey);
}
