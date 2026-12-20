import 'package:material_ui/material_ui.dart';

/// Theme-aware chart color tokens for PocketLedger.
///
/// Feature widgets must pull chart colors from here instead of hardcoding
/// `Color` constants.
abstract final class AppChartPalette {
  static const List<Color> _lightPalette = <Color>[
    Color(0xFF0F766E), // Deep teal accent
    Color(0xFF2563EB), // Blue
    Color(0xFFD97706), // Amber
    Color(0xFF7C3AED), // Violet
    Color(0xFFDB2777), // Rose
    Color(0xFF475569), // Slate
  ];

  static const List<Color> _darkPalette = <Color>[
    Color(0xFF2DD4BF), // Light teal accent
    Color(0xFF60A5FA), // Light blue
    Color(0xFFFBBF24), // Light amber
    Color(0xFFA78BFA), // Light violet
    Color(0xFFF472B6), // Light rose
    Color(0xFF94A3B8), // Light slate
  ];

  static List<Color> forBrightness(Brightness brightness) {
    return brightness == Brightness.dark ? _darkPalette : _lightPalette;
  }

  static Color at(ColorScheme colorScheme, int index) {
    final palette = forBrightness(colorScheme.brightness);
    return palette[index % palette.length];
  }

  /// Chart track color derived from the current theme tokens.
  static Color track(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerHigh;
}
