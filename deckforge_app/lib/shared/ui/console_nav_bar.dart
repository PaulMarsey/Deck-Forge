import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_motion.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:material_ui/material_ui.dart';

/// One place the nav bar can go.
@immutable
class ConsoleNavDestination {
  /// Creates a destination.
  const ConsoleNavDestination({required this.icon, required this.label});

  /// Its icon.
  final IconData icon;

  /// Its name.
  final String label;
}

/// The nav bar, built like a strip of console buttons.
///
/// The active button's lamp lights above its icon, which also brightens and
/// is marked selected for screen readers, so colour is never the only sign.
/// On a phone it runs along the bottom; on a wide screen it sits in the
/// header with [inline] set.
class ConsoleNavBar extends StatelessWidget {
  /// Creates a nav bar.
  const ConsoleNavBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.semanticLabel,
    this.inline = false,
    super.key,
  });

  /// Where it can go, in order.
  final List<ConsoleNavDestination> destinations;

  /// The destination showing now.
  final int selectedIndex;

  /// Called with a destination's index when it's chosen.
  final ValueChanged<int> onSelected;

  /// What screen readers call the bar.
  final String semanticLabel;

  /// Whether the bar sits in the header rather than along the bottom.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (var i = 0; i < destinations.length; i++)
        _ConsoleNavItem(
          destination: destinations[i],
          selected: i == selectedIndex,
          onTap: () => onSelected(i),
          inline: inline,
        ),
    ];
    final row = Row(
      mainAxisSize: inline ? MainAxisSize.min : MainAxisSize.max,
      children: [
        for (final item in items)
          if (inline) item else Expanded(child: item),
      ],
    );
    final labelled = Semantics(
      container: true,
      label: semanticLabel,
      child: row,
    );
    if (inline) return labelled;
    return _BottomConsole(child: labelled);
  }
}

class _BottomConsole extends StatelessWidget {
  const _BottomConsole({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.console,
        border: Border(top: BorderSide(color: colors.consoleEdge)),
        boxShadow: shapes.slabShadow,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(height: shapes.navHeight, child: child),
      ),
    );
  }
}

class _ConsoleNavItem extends StatelessWidget {
  const _ConsoleNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
    required this.inline,
  });

  final ConsoleNavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final ink = selected ? colors.glowCore : colors.onFloorMuted;
    final label = Theme.of(context).textTheme.labelSmall?.copyWith(color: ink);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        highlightColor: colors.glow.withValues(alpha: 0.12),
        borderRadius: shapes.control,
        child: Padding(
          // Along the bottom the six items share the width evenly, so they
          // get no side padding of their own: "Collection" needs it all.
          padding: EdgeInsets.symmetric(horizontal: inline ? shapes.gap : 0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: shapes.tightGap,
            children: [
              _Lamp(on: selected),
              Icon(destination.icon, color: ink),
              Text(
                destination.label,
                style: label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Lamp extends StatelessWidget {
  const _Lamp({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final motion = LabMotion.of(context);
    return AnimatedContainer(
      duration: resolveMotion(context, motion.short),
      curve: motion.enter,
      width: shapes.gutter * 2,
      height: shapes.lampHeight,
      decoration: BoxDecoration(
        color: on ? colors.glow : colors.consoleEdge.withValues(alpha: 0.4),
        borderRadius: shapes.control,
        boxShadow: on
            ? [BoxShadow(color: colors.glow, blurRadius: shapes.gap)]
            : const [],
      ),
    );
  }
}
