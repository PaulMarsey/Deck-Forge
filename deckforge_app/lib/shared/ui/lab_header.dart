import 'package:deckforge/l10n/app_localizations.dart';
import 'package:deckforge/shared/ui/header_scene_painter.dart';
import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:material_ui/material_ui.dart';

/// The steel header band: the name, a quiet lab corner and, on wide
/// screens, the nav bar.
class LabHeader extends StatelessWidget {
  /// Creates the header, with [nav] placed in it on wide screens.
  const LabHeader({this.nav, super.key});

  /// The nav bar, when it lives in the header.
  final Widget? nav;

  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final shapes = LabShapes.of(context);
    final navBar = nav;
    final title = Theme.of(context).textTheme.headlineSmall?.copyWith(
      color: colors.glowCore,
      shadows: [Shadow(color: colors.glow, blurRadius: shapes.gap)],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.console,
        border: Border(bottom: BorderSide(color: colors.consoleEdge)),
      ),
      child: SizedBox(
        height: shapes.headerHeight + (navBar == null ? 0 : shapes.gap),
        child: Stack(
          children: [
            if (navBar == null)
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: HeaderScenePainter(
                      HeaderScene(
                        cable: colors.cable,
                        strap: colors.strap,
                        steel: colors.floor,
                        rim: colors.consoleEdge,
                        glow: colors.glow,
                        glowCore: colors.glowCore,
                        rtl: Directionality.of(context) == TextDirection.rtl,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: shapes.gutter,
                ),
                child: Row(
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        AppLocalizations.of(context).appTitle,
                        style: title,
                      ),
                    ),
                    // On a narrow wide screen, or with large text, the nav
                    // scrolls rather than overflowing.
                    if (navBar != null)
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: navBar,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
