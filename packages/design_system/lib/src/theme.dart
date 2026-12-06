import 'package:flutter/material.dart';

/// Single source of truth for the Daily Gallery visual language.
///
/// Mirrors `docs/design-spec.md` v1.2.0 and `prototype/styles.css`.
/// Widgets must consume these tokens instead of declaring raw colours,
/// radii, spacing or shadows locally.
abstract final class GalleryColors {
  // Surfaces
  static const surface = Color(0xFFFAFAFA);
  static const surfaceElevated = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF2F2F0);
  static const surfaceSubtleHover = Color(0xFFE8E8E5);

  // Text / controls
  static const inkPrimary = Color(0xFF171717);
  static const inkSecondary = Color(0xFF5C5C5C);
  static const inkMuted = Color(0xFF737373);
  static const inkInverse = Color(0xFFFAFAFA);

  // Borders
  static const borderHairline = Color(0x14171717); // rgba(23,23,23,.08)
  static const borderStrong = Color(0x29171717); // rgba(23,23,23,.16)

  // Map / globe accent. This yellow is reserved for photo markers.
  static const markerAccent = Color(0xFFF4D92C);
  static const markerGlow = Color(0x61F4D92C); // rgba(244,217,44,.38)

  // Status
  static const danger = Color(0xFFC81E1E);
  static const dangerBackground = Color(0xFFFEF2F2);
  static const success = Color(0xFF15803D);
  static const warning = Color(0xFFB45309);

  // Geographic palette used by the light map canvas.
  static const mapLand = Color(0xFFF4F3EE);
  static const mapRoad = Color(0xFFFFFFFF);
  static const mapGreen = Color(0xFFDDEED8);
  static const mapWater = Color(0xFFC6E3F6);

  // Backwards-compatible aliases used by older widgets. New code should use
  // the semantic names above.
  static const paper = surface;
  static const paperElevated = surfaceElevated;
  static const ink = inkPrimary;
  static const accent = inkPrimary;
  static const accentSoft = surfaceSubtle;
  static const line = borderHairline;

  // Dark mode is intentionally quiet; the product primarily ships light.
  static const nightSurface = Color(0xFF111111);
  static const nightElevated = Color(0xFF1B1B1B);
  static const nightInk = Color(0xFFF5F5F5);
  static const nightMuted = Color(0xFFA3A3A3);
  static const nightLine = Color(0xFF2E2E2E);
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
  static const timelineBottomPadding = 124.0;
}

abstract final class GalleryRadii {
  /// Inputs, text fields.
  static const input = 16.0;

  /// Bottom sheets, preview cards and dialogs.
  static const sheet = 24.0;

  /// Timeline photo cards.
  static const card = 28.0;

  /// Picker thumbnails / inner list containers.
  static const thumbnail = 22.0;

  static const pill = 9999.0;

  // Legacy aliases.
  static const sm = input;
  static const md = sheet;
  static const lg = card;
}

abstract final class GalleryShadows {
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x0D171717), blurRadius: 12, offset: Offset(0, 2)),
  ];

  static const float = <BoxShadow>[
    BoxShadow(color: Color(0x1A171717), blurRadius: 16, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x0F171717), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const sheet = <BoxShadow>[
    BoxShadow(color: Color(0x24171717), blurRadius: 32, offset: Offset(0, -8)),
  ];
}

abstract final class GalleryDurations {
  static const quick = Duration(milliseconds: 160);
  static const normal = Duration(milliseconds: 260);
}

ThemeData buildGalleryTheme({required Brightness brightness}) {
  final isDark = brightness == Brightness.dark;
  final surface = isDark ? GalleryColors.nightSurface : GalleryColors.surface;
  final elevated = isDark
      ? GalleryColors.nightElevated
      : GalleryColors.surfaceElevated;
  final ink = isDark ? GalleryColors.nightInk : GalleryColors.inkPrimary;
  final muted = isDark ? GalleryColors.nightMuted : GalleryColors.inkSecondary;
  final line = isDark ? GalleryColors.nightLine : GalleryColors.borderHairline;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: ink,
    onPrimary: isDark ? GalleryColors.nightSurface : GalleryColors.inkInverse,
    secondary: muted,
    onSecondary: surface,
    error: GalleryColors.danger,
    onError: Colors.white,
    surface: surface,
    onSurface: ink,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: surface,
    fontFamilyFallback: const [
      'PingFang SC',
      'Noto Sans SC',
      'Hiragino Sans GB',
      'sans-serif',
    ],
  );

  final titleStyle = TextStyle(
    color: ink,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: titleStyle.copyWith(
        fontSize: 28,
        height: 1.2,
        letterSpacing: -0.8,
      ),
      headlineSmall: titleStyle.copyWith(fontSize: 24, height: 1.2),
      titleLarge: titleStyle.copyWith(fontSize: 20, height: 1.25),
      titleMedium: titleStyle.copyWith(fontSize: 15, height: 1.3),
      bodyLarge: TextStyle(color: ink, fontSize: 15, height: 1.5),
      bodyMedium: TextStyle(color: ink, fontSize: 15, height: 1.5),
      labelLarge: TextStyle(
        color: ink,
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: titleStyle.copyWith(fontSize: 18),
    ),
    cardTheme: CardThemeData(
      color: elevated,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.sheet),
        side: BorderSide(color: line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: elevated,
      constraints: const BoxConstraints(minHeight: 52),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: TextStyle(color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.input),
        borderSide: BorderSide(color: line, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.input),
        borderSide: BorderSide(color: line, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.input),
        borderSide: BorderSide(color: ink, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.input),
        borderSide: const BorderSide(color: GalleryColors.danger, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.input),
        borderSide: const BorderSide(color: GalleryColors.danger, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: isDark
            ? GalleryColors.nightSurface
            : GalleryColors.inkInverse,
        disabledBackgroundColor: muted.withValues(alpha: 0.32),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        textStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.pill),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: elevated,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: BorderSide(color: line),
        textStyle: base.textTheme.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.pill),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GalleryRadii.pill),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size.square(48),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(GalleryRadii.sheet),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: TextStyle(
        color: isDark ? GalleryColors.nightSurface : GalleryColors.inkInverse,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GalleryRadii.pill),
      ),
    ),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
  );
}
