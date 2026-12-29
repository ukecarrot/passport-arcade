import 'package:material_ui/material_ui.dart';

/// Midnight Cabin Lounge visual palette for Passport Arcade.
///
/// Designed for comfortable night-flight viewing, crisp OLED contrast, and
/// warm editorial boarding-pass charm.
class HubTheme {
  static const Color cabinBg = Color(0xFF0A1120);
  static const Color cabinSurface = Color(0xFF121C30);
  static const Color cabinCard = Color(0xFF17233B);
  static const Color cabinBorder = Color(0xFF263656);

  static const Color gold = Color(0xFFF2B84B);
  static const Color coral = Color(0xFFF06449);
  static const Color teal = Color(0xFF2EC4B6);
  static const Color emerald = Color(0xFF34D399);
  static const Color cream = Color(0xFFF6F2E9);
  static const Color mist = Color(0xFF96A9C9);
  static const Color danger = Color(0xFFEF5350);

  static ThemeData build() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: cabinBg,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        secondary: teal,
        tertiary: coral,
        surface: cabinSurface,
        onPrimary: Color(0xFF0A1120),
        onSecondary: Color(0xFF0A1120),
        onSurface: cream,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: cabinBg,
        foregroundColor: cream,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: cabinCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cabinBorder, width: 1),
        ),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: cream,
        displayColor: cream,
      ),
    );
  }
}
