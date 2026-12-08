import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_theme.dart';
import 'package:material_ui/material_ui.dart';

/// A slab: the pale lab-table surface that content sits on.
///
/// Rimmed in machined steel, lit along its top edge by a thin line of cyan,
/// and casting a shadow onto the floor. Everything inside uses the slab
/// theme, so text, fields and buttons dress themselves for a pale surface.
class LabSlab extends StatelessWidget {
  /// Creates a slab holding [children], with an optional [title].
  const LabSlab({required this.children, this.title, super.key});

  /// The heading at the top of the slab, if any.
  final String? title;

  /// What sits on the slab, top to bottom.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slab,
        borderRadius: shapes.slab,
        border: Border.all(color: colors.consoleEdge, width: shapes.rimWidth),
        boxShadow: shapes.slabShadow,
      ),
      child: Stack(
        children: [
          Theme(
            data: LabThemes.slab,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: EdgeInsets.all(shapes.slabPadding),
                child: _SlabContent(title: title, children: children),
              ),
            ),
          ),
          PositionedDirectional(
            top: 0,
            start: shapes.slabPadding,
            end: shapes.slabPadding,
            child: const SlabLight(),
          ),
        ],
      ),
    );
  }
}

class _SlabContent extends StatelessWidget {
  const _SlabContent({required this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final heading = title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: LabShapes.of(context).gap,
      children: [
        if (heading != null)
          Semantics(
            header: true,
            child: Text(heading, style: Theme.of(context).textTheme.titleLarge),
          ),
        ...children,
      ],
    );
  }
}

/// The thin line of cyan light along a slab's top edge, as if lit by the
/// machine above it.
class SlabLight extends StatelessWidget {
  /// Creates the light line.
  const SlabLight({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    return ExcludeSemantics(
      child: Container(
        height: shapes.rimWidth * 2,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              colors.glow.withValues(alpha: 0),
              colors.glow,
              colors.glowCore,
              colors.glow,
              colors.glow.withValues(alpha: 0),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: colors.glow.withValues(alpha: 0.45),
              blurRadius: shapes.gap,
            ),
          ],
        ),
      ),
    );
  }
}

/// A scrolling page of slabs, centred and capped in width on big screens.
class LabPage extends StatelessWidget {
  /// Creates a page holding [children], top to bottom.
  const LabPage({required this.children, super.key});

  /// The slabs on the page.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final shapes = LabShapes.of(context);
    return ListView(
      padding: EdgeInsets.all(shapes.gutter),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: shapes.contentMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: shapes.gutter,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}

/// Centres [child] and caps its width on big screens, for content placed
/// straight into a scroll view rather than a [LabPage].
class ContentColumn extends StatelessWidget {
  /// Creates the column around [child].
  const ContentColumn({required this.child, super.key});

  /// What it holds.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: LabShapes.of(context).contentMaxWidth,
        ),
        // Full width up to the cap, so headings line up with the slabs
        // rather than centring on their own.
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
