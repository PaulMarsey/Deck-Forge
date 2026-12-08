import 'package:deckforge/features/collection/data/legacy_source.dart';

/// The legacy source on platforms without browser storage: always empty.
LegacySource createLegacySource() => const _NoLegacySource();

class _NoLegacySource implements LegacySource {
  const _NoLegacySource();

  @override
  bool get isAvailable => false;

  @override
  String? read() => null;
}
