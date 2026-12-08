import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Which haptic, if any, each kind of event fires.
///
/// Call sites name an event, never an intensity. A null slot is a declared
/// silence: the design chose no haptic there.
@immutable
class LabHaptics extends ThemeExtension<LabHaptics> {
  /// Creates a haptic map.
  const LabHaptics({this.select, this.commit, this.reject, this.success});

  /// The standard map.
  static const LabHaptics standard = LabHaptics(
    select: HapticFeedback.selectionClick,
    commit: HapticFeedback.lightImpact,
    reject: HapticFeedback.lightImpact,
    success: HapticFeedback.mediumImpact,
  );

  /// Choosing between options, such as a nav tab.
  final Future<void> Function()? select;

  /// A change being committed, such as an import starting.
  final Future<void> Function()? commit;

  /// Input that can't be used, such as a file that isn't a ManaBox export.
  final Future<void> Function()? reject;

  /// A task finishing, such as an import completing.
  final Future<void> Function()? success;

  /// The map for [context]. Asserts if the theme was built without it.
  static LabHaptics of(BuildContext context) {
    final haptics = Theme.of(context).extension<LabHaptics>();
    assert(haptics != null, 'LabHaptics missing: use LabThemes.');
    return haptics!;
  }

  @override
  LabHaptics copyWith({
    Future<void> Function()? select,
    Future<void> Function()? commit,
    Future<void> Function()? reject,
    Future<void> Function()? success,
  }) {
    return LabHaptics(
      select: select ?? this.select,
      commit: commit ?? this.commit,
      reject: reject ?? this.reject,
      success: success ?? this.success,
    );
  }

  // Functions don't interpolate; snap at the halfway point on purpose.
  @override
  LabHaptics lerp(ThemeExtension<LabHaptics>? other, double t) {
    if (other is! LabHaptics) return this;
    return t < 0.5 ? this : other;
  }
}
