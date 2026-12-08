import 'package:material_ui/material_ui.dart';

/// The display face: Chakra Petch, squared like machined parts.
const String labDisplayFamily = 'ChakraPetch';

/// The body face: IBM Plex Sans, an engineering-manual grotesk.
const String labBodyFamily = 'IBMPlexSans';

/// Faces to fall back to for scripts the bundled fonts don't cover.
const List<String> labFallback = ['Roboto', 'Noto Sans', 'sans-serif'];

/// The type scale, coloured with [ink] (main) and [muted] (secondary).
///
/// Headings and numbers use Chakra Petch; reading text and controls use
/// IBM Plex Sans. Weight is set with `FontWeight` only, which drives the
/// variable font's weight axis.
TextTheme buildLabTextTheme({required Color ink, required Color muted}) {
  TextStyle display(double size, FontWeight weight, double tracking) =>
      TextStyle(
        fontFamily: labDisplayFamily,
        fontFamilyFallback: labFallback,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: tracking,
        height: 1.1,
        color: ink,
      );
  TextStyle body(double size, FontWeight weight, double height, Color color) =>
      TextStyle(
        fontFamily: labBodyFamily,
        fontFamilyFallback: labFallback,
        fontSize: size,
        fontWeight: weight,
        height: height,
        color: color,
      );
  return TextTheme(
    displayLarge: display(56, FontWeight.w700, 1),
    displayMedium: display(44, FontWeight.w700, 0.8),
    displaySmall: display(34, FontWeight.w600, 0.5),
    headlineMedium: display(28, FontWeight.w600, 0.4),
    headlineSmall: display(24, FontWeight.w600, 0.3),
    titleLarge: display(20, FontWeight.w600, 0.3),
    titleMedium: display(17, FontWeight.w600, 0.2),
    titleSmall: display(15, FontWeight.w600, 0.2),
    bodyLarge: body(16, FontWeight.w400, 1.5, ink),
    bodyMedium: body(15, FontWeight.w400, 1.45, ink),
    bodySmall: body(13, FontWeight.w400, 1.4, muted),
    labelLarge: body(15, FontWeight.w600, 1.2, ink),
    labelMedium: body(13, FontWeight.w500, 1.2, ink),
    labelSmall: body(12, FontWeight.w500, 1.2, muted),
  );
}
