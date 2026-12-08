import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether haptics are on. The one switch every haptic goes through.
final hapticsEnabledProvider = Provider<bool>((ref) => true);

/// Fires the haptic in [slot] once, if haptics are on and the slot isn't a
/// declared silence.
void fireHaptic(WidgetRef ref, Future<void> Function()? slot) {
  if (slot == null || !ref.read(hapticsEnabledProvider)) return;
  unawaited(slot());
}
