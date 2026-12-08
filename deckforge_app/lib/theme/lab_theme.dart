import 'package:deckforge/theme/lab_colors.dart';
import 'package:deckforge/theme/lab_haptics.dart';
import 'package:deckforge/theme/lab_mana.dart';
import 'package:deckforge/theme/lab_motion.dart';
import 'package:deckforge/theme/lab_shapes.dart';
import 'package:deckforge/theme/lab_typography.dart';
import 'package:material_ui/material_ui.dart';

/// The two themes the app uses.
///
/// There is one look, a night lab, so there is no light/dark switch. The
/// floor theme dresses the screen, header and nav bar; the slab theme
/// dresses everything placed on a slab, so Material widgets inside a slab
/// (fields, buttons, lists) theme themselves for its pale surface.
abstract final class LabThemes {
  /// The night floor: dark, for the screen, header and nav bar.
  static final ThemeData floor = _build(
    brightness: Brightness.dark,
    surface: LabColors.night.floor,
    ink: LabColors.night.onFloor,
    muted: LabColors.night.onFloorMuted,
    accent: LabColors.night.glow,
    onAccent: LabColors.night.floor,
    outline: LabColors.night.consoleEdge,
    well: LabColors.night.console,
    danger: LabColors.night.danger,
  );

  /// A slab: pale, for content placed on a slab.
  static final ThemeData slab = _build(
    brightness: Brightness.light,
    surface: LabColors.night.slab,
    ink: LabColors.night.onSlab,
    muted: LabColors.night.onSlabMuted,
    accent: LabColors.night.glowOnSlab,
    onAccent: LabColors.night.slabWell,
    outline: LabColors.night.onSlabMuted,
    well: LabColors.night.slabWell,
    danger: LabColors.night.dangerOnSlab,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color surface,
    required Color ink,
    required Color muted,
    required Color accent,
    required Color onAccent,
    required Color outline,
    required Color well,
    required Color danger,
  }) {
    const colors = LabColors.night;
    const shapes = LabShapes.standard;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: colors.cable,
      onSecondary: colors.onFloor,
      error: danger,
      onError: surface,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerHighest: well,
      surfaceContainerHigh: well,
      surfaceContainer: well,
      outline: outline,
      outlineVariant: outline,
    );
    final text = buildLabTextTheme(ink: ink, muted: muted);
    final controlShape = RoundedRectangleBorder(borderRadius: shapes.control);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.floor,
      canvasColor: surface,
      textTheme: text,
      fontFamily: labBodyFamily,
      splashFactory: NoSplash.splashFactory,
      iconTheme: IconThemeData(color: ink),
      extensions: const [
        LabColors.night,
        LabShapes.standard,
        LabMotion.standard,
        LabHaptics.standard,
        LabMana.standard,
      ],
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.console,
          foregroundColor: colors.glowCore,
          disabledBackgroundColor: colors.console.withValues(alpha: 0.5),
          disabledForegroundColor: colors.onFloorMuted,
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
          shape: controlShape,
          side: BorderSide(color: colors.glow, width: shapes.rimWidth),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
          shape: controlShape,
          side: BorderSide(color: outline, width: shapes.rimWidth),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
          shape: controlShape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: well,
        border: OutlineInputBorder(
          borderRadius: shapes.control,
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: shapes.control,
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: shapes.control,
          borderSide: BorderSide(color: accent, width: 2),
        ),
        hintStyle: text.bodyMedium?.copyWith(color: muted),
      ),
      dividerTheme: DividerThemeData(
        color: brightness == Brightness.light
            ? colors.slabHairline
            : colors.consoleEdge,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
    );
  }
}
