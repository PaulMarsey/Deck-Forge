import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:material_ui/material_ui.dart';

/// One row of a list drawn as a single slab: strips stacked together read
/// as one slab, with a hairline between rows and the slab's rounded corners
/// on the first and last.
class SlabStrip extends StatelessWidget {
  /// Creates a strip holding [child].
  const SlabStrip({
    required this.child,
    required this.first,
    required this.last,
    this.onTap,
    super.key,
  });

  /// What the row shows.
  final Widget child;

  /// Whether it's the top row, which gets the slab's top corners.
  final bool first;

  /// Whether it's the bottom row, which gets the slab's bottom corners.
  final bool last;

  /// Called when the row is tapped, or null if it can't be.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final corner = Radius.circular(shapes.slabRadius);
    final rim = BorderSide(color: colors.consoleEdge, width: shapes.rimWidth);
    final radius = BorderRadius.vertical(
      top: first ? corner : Radius.zero,
      bottom: last ? corner : Radius.zero,
    );
    final content = Padding(
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: shapes.slabPadding,
        vertical: shapes.gap,
      ),
      child: child,
    );
    final tap = onTap;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slab,
        borderRadius: radius,
        // Rim-coloured sides only: Flutter can't round a border whose sides
        // differ in colour, so the hairline between rows is its own strip.
        border: Border(
          left: rim,
          right: rim,
          top: first ? rim : BorderSide.none,
          bottom: last ? rim : BorderSide.none,
        ),
      ),
      child: Theme(
        data: LabThemes.slab,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tap == null)
                content
              else
                InkWell(
                  onTap: tap,
                  borderRadius: radius,
                  highlightColor: colors.glowOnSlab.withValues(alpha: 0.08),
                  child: content,
                ),
              if (!last)
                SizedBox(
                  height: shapes.rimWidth,
                  child: ColoredBox(color: colors.slabHairline),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
