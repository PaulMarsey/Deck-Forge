import 'package:deckforge/shared/ui/lab_slab.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:material_ui/material_ui.dart';

/// A slab saying what a section will do once it moves into the app.
class ComingNextSlab extends StatelessWidget {
  /// Creates the slab.
  const ComingNextSlab({
    required this.icon,
    required this.title,
    required this.body,
    super.key,
  });

  /// The section's icon.
  final IconData icon;

  /// What's coming.
  final String title;

  /// What it will do.
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    return LabSlab(
      title: title,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: shapes.gap,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.console,
                borderRadius: shapes.control,
                border: Border.all(color: colors.glow, width: shapes.rimWidth),
              ),
              child: Padding(
                padding: EdgeInsets.all(shapes.tightGap * 1.5),
                child: Icon(icon, color: colors.glowCore),
              ),
            ),
            Expanded(child: Text(body)),
          ],
        ),
      ],
    );
  }
}
