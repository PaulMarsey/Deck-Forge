import 'package:deckforge/shared/ui/coming_next_slab.dart';
import 'package:deckforge/shared/ui/lab_slab.dart';
import 'package:material_ui/material_ui.dart';

/// A section that hasn't moved into the app yet, saying what it will do.
class ComingNextScreen extends StatelessWidget {
  /// Creates the screen.
  const ComingNextScreen({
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
    return LabPage(
      children: [ComingNextSlab(icon: icon, title: title, body: body)],
    );
  }
}
