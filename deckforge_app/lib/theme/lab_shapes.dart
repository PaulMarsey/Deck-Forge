import 'package:deckforge/theme/primitives.dart';
import 'package:material_ui/material_ui.dart';

/// Shape, spacing and elevation tokens.
///
/// Slabs and controls are machined parts: small radii, nested corners kept
/// concentric (an inner radius is the outer radius minus its padding).
@immutable
class LabShapes extends ThemeExtension<LabShapes> {
  /// Creates shape tokens.
  const LabShapes({
    required this.slabRadius,
    required this.controlRadius,
    required this.rimWidth,
    required this.gutter,
    required this.slabPadding,
    required this.gap,
    required this.tightGap,
    required this.navHeight,
    required this.headerHeight,
    required this.lampHeight,
    required this.contentMaxWidth,
    required this.wideBreakpoint,
  });

  /// The standard sizes.
  static const LabShapes standard = LabShapes(
    slabRadius: 8,
    controlRadius: 5,
    rimWidth: 1,
    gutter: 16,
    slabPadding: 18,
    gap: 12,
    tightGap: 6,
    navHeight: 64,
    headerHeight: 64,
    lampHeight: 3,
    contentMaxWidth: 760,
    wideBreakpoint: 760,
  );

  /// Corner radius of a slab.
  final double slabRadius;

  /// Corner radius of buttons, fields and chips.
  final double controlRadius;

  /// Width of a machined rim.
  final double rimWidth;

  /// Space between the screen edge and the first slab.
  final double gutter;

  /// Space inside a slab.
  final double slabPadding;

  /// Space between items.
  final double gap;

  /// Space between tightly related items.
  final double tightGap;

  /// Height of the phone nav bar, not counting the safe area.
  final double navHeight;

  /// Height of the header band.
  final double headerHeight;

  /// Height of the lamp strip over the active nav item.
  final double lampHeight;

  /// The widest content column on a large screen.
  final double contentMaxWidth;

  /// Screens at least this wide put the nav bar in the header.
  final double wideBreakpoint;

  /// The slab's corners.
  BorderRadius get slab => BorderRadius.circular(slabRadius);

  /// A control's corners.
  BorderRadius get control => BorderRadius.circular(controlRadius);

  /// The shadow a slab casts onto the floor.
  List<BoxShadow> get slabShadow => const [
    BoxShadow(color: Primitives.shadow, blurRadius: 18, offset: Offset(0, 8)),
  ];

  /// The tokens for [context]. Asserts if the theme was built without them.
  static LabShapes of(BuildContext context) {
    final shapes = Theme.of(context).extension<LabShapes>();
    assert(shapes != null, 'LabShapes missing: use LabThemes.');
    return shapes!;
  }

  @override
  LabShapes copyWith({
    double? slabRadius,
    double? controlRadius,
    double? rimWidth,
    double? gutter,
    double? slabPadding,
    double? gap,
    double? tightGap,
    double? navHeight,
    double? headerHeight,
    double? lampHeight,
    double? contentMaxWidth,
    double? wideBreakpoint,
  }) {
    return LabShapes(
      slabRadius: slabRadius ?? this.slabRadius,
      controlRadius: controlRadius ?? this.controlRadius,
      rimWidth: rimWidth ?? this.rimWidth,
      gutter: gutter ?? this.gutter,
      slabPadding: slabPadding ?? this.slabPadding,
      gap: gap ?? this.gap,
      tightGap: tightGap ?? this.tightGap,
      navHeight: navHeight ?? this.navHeight,
      headerHeight: headerHeight ?? this.headerHeight,
      lampHeight: lampHeight ?? this.lampHeight,
      contentMaxWidth: contentMaxWidth ?? this.contentMaxWidth,
      wideBreakpoint: wideBreakpoint ?? this.wideBreakpoint,
    );
  }

  @override
  LabShapes lerp(ThemeExtension<LabShapes>? other, double t) {
    if (other is! LabShapes) return this;
    double mix(double a, double b) => a + (b - a) * t;
    return LabShapes(
      slabRadius: mix(slabRadius, other.slabRadius),
      controlRadius: mix(controlRadius, other.controlRadius),
      rimWidth: mix(rimWidth, other.rimWidth),
      gutter: mix(gutter, other.gutter),
      slabPadding: mix(slabPadding, other.slabPadding),
      gap: mix(gap, other.gap),
      tightGap: mix(tightGap, other.tightGap),
      navHeight: mix(navHeight, other.navHeight),
      headerHeight: mix(headerHeight, other.headerHeight),
      lampHeight: mix(lampHeight, other.lampHeight),
      contentMaxWidth: mix(contentMaxWidth, other.contentMaxWidth),
      wideBreakpoint: mix(wideBreakpoint, other.wideBreakpoint),
    );
  }
}
