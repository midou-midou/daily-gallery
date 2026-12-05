import 'package:flutter/material.dart';

/// Design tokens are the only place raw values live. Widgets consume these,
/// never ad-hoc paddings or colors.
abstract final class GalleryColors {
  static const paper = Color(0xFFF7F3EC);
  static const paperElevated = Color(0xFFFFFDF8);
  static const ink = Color(0xFF1C1A17);
  static const inkMuted = Color(0xFF6B645B);
  static const accent = Color(0xFFD2603A);
  static const accentSoft = Color(0xFFF3DDD3);
  static const line = Color(0xFFE2DACD);
  static const success = Color(0xFF3D7A5A);
  static const warning = Color(0xFFB4812C);
  static const danger = Color(0xFFB3402F);

  static const nightPaper = Color(0xFF141210);
  static const nightElevated = Color(0xFF1E1B18);
  static const nightInk = Color(0xFFF3EDE3);
  static const nightMuted = Color(0xFFA79E92);
  static const nightLine = Color(0xFF2E2A25);
}

abstract final class GallerySpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
  static const gutter = 20.0;
}

abstract final class GalleryRadii {
  static const sm = 8.0;
  static const md = 14.0;
  static const lg = 22.0;
  static const pill = 999.0;
}

abstract final class GalleryDurations {
  static const quick = Duration(milliseconds: 160);
  static const normal = Duration(milliseconds: 260);
}

ThemeData buildGalleryTheme({required Brightness brightness}) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: GalleryColors.accent,
    onPrimary: Colors.white,
    secondary: isDark ? GalleryColors.nightInk : GalleryColors.ink,
    onSecondary: isDark ? GalleryColors.nightPaper : GalleryColors.paper,
    error: GalleryColors.danger,
    onError: Colors.white,
    surface: isDark ? GalleryColors.nightPaper : GalleryColors.paper,
    onSurface: isDark ? GalleryColors.nightInk : GalleryColors.ink,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontSize: 34,
        height: 1.1,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.6,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.45,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontSize: 13,
        letterSpacing: 0.4,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: base.textTheme.headlineSmall?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: isDark ? GalleryColors.nightElevated : GalleryColors.paperElevated,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.md),
        side: BorderSide(
          color: isDark ? GalleryColors.nightLine : GalleryColors.line,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark
          ? GalleryColors.nightElevated
          : GalleryColors.paperElevated,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: GallerySpacing.md,
        vertical: GallerySpacing.sm,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.sm),
        borderSide: BorderSide(
          color: isDark ? GalleryColors.nightLine : GalleryColors.line,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.sm),
        borderSide: BorderSide(
          color: isDark ? GalleryColors.nightLine : GalleryColors.line,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.sm),
        borderSide: const BorderSide(color: GalleryColors.accent, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: GalleryColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: GallerySpacing.lg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.pill),
        ),
        textStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 15,
          letterSpacing: 0.2,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? GalleryColors.nightInk : GalleryColors.ink,
      contentTextStyle: TextStyle(
        color: isDark ? GalleryColors.nightPaper : GalleryColors.paper,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: isDark ? GalleryColors.nightLine : GalleryColors.line,
      thickness: 1,
      space: 1,
    ),
  );
}
