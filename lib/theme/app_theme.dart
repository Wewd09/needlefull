import 'package:flutter/material.dart';

/// Extravagant coral-gold-teal color palette and Material 3 themes inspired
/// by layered silk-wave art.
class AppTheme {
  AppTheme._();

  static const Color jewelTeal = Color(0xFF0E7C74);
  static const Color deepEmerald = Color(0xFF094D4A);
  static const Color mintTeal = Color(0xFF4EC2B0);
  static const Color coralRed = Color(0xFFE35D52);
  static const Color apricotGold = Color(0xFFF6B26B);
  static const Color champagneCream = Color(0xFFFFF4DC);
  static const Color warmIvory = Color(0xFFFFFAF2);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: jewelTeal,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFC8F3EC),
      onPrimaryContainer: Color(0xFF043734),
      secondary: coralRed,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFFDAD5),
      onSecondaryContainer: Color(0xFF5C1510),
      tertiary: Color(0xFFD97724),
      onTertiary: Colors.white,
      tertiaryContainer: champagneCream,
      onTertiaryContainer: Color(0xFF4A2500),
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      surface: warmIvory,
      onSurface: Color(0xFF1A1C1B),
      surfaceContainerHighest: Color(0xFFF4EAE0),
      onSurfaceVariant: Color(0xFF544B44),
      outline: Color(0xFF8B7F75),
      outlineVariant: Color(0xFFE2D4C6),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFF1A2A29),
      onInverseSurface: Color(0xFFF0F4F3),
      inversePrimary: mintTeal,
    );

    return _buildTheme(scheme);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: mintTeal,
      onPrimary: Color(0xFF003733),
      primaryContainer: Color(0xFF0D5953),
      onPrimaryContainer: Color(0xFFBDF7EC),
      secondary: Color(0xFFFF8B7E),
      onSecondary: Color(0xFF5A120C),
      secondaryContainer: Color(0xFF7D271E),
      onSecondaryContainer: Color(0xFFFFDAD5),
      tertiary: apricotGold,
      onTertiary: Color(0xFF452400),
      tertiaryContainer: Color(0xFF663800),
      onTertiaryContainer: champagneCream,
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      errorContainer: Color(0xFF93000A),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: Color(0xFF0B191A),
      onSurface: Color(0xFFF4EFEA),
      surfaceContainerHighest: Color(0xFF1A2D2E),
      onSurfaceVariant: Color(0xFFC8BEB5),
      outline: Color(0xFF8F867D),
      outlineVariant: Color(0xFF2D4041),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: warmIvory,
      onInverseSurface: Color(0xFF1A1C1B),
      inversePrimary: jewelTeal,
    );

    return _buildTheme(scheme);
  }

  static ThemeData _buildTheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface.withValues(alpha: 0.92),
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 2,
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 2 : 1,
        color: isDark
            ? const Color(0xFF132628).withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? const Color(0xFF172C2E).withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.88),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface.withValues(alpha: 0.96),
        indicatorColor: scheme.primaryContainer,
      ),
    );
  }
}
