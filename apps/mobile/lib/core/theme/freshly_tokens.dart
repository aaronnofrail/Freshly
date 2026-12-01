import 'package:flutter/material.dart';

/// Botanical Bento color palette aligned with `docs/product/DESIGN_TOKEN.md`.
abstract final class FreshlyColors {
  // Brand & Ink
  static const Color primary = Color(0xFF174C3C);
  static const Color primaryDark = Color(0xFF10372B);
  static const Color primaryLight = Color(0xFFE7EFEA);
  static const Color secondary = Color(0xFFA8B8A0);
  static const Color accent = Color(0xFFF2A65A);
  static const Color accentHover = Color(0xFFE69645);
  static const Color accentSoft = Color(0xFFFDF3E3);
  static const Color ink = Color(0xFF1E2823);
  static const Color inkSecondary = Color(0xFFC7D3CA);
  static const Color inkBorder = Color(0x1FFFFFFF);
  static const Color highlightBorder = Color(0x1F1E2823);

  // Surfaces & Glass
  static const Color background = Color(0xFFF7F5EF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF0EDE4);
  static const Color glassSurface = Color(0x8FFFFFFF);
  static const Color glassBorder = Color(0x9EFFFFFF);
  static const Color border = Color(0xFFD5DDD6);

  // Text
  static const Color textPrimary = Color(0xFF1E2823);
  static const Color textSecondary = Color(0xFF526058);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // Semantic
  static const Color success = Color(0xFF2F7D55);
  static const Color successSurface = Color(0xFFEAF5EF);
  static const Color successBorder = Color(0xFFB3DBC4);

  static const Color warning = Color(0xFFD98B24);
  static const Color warningText = Color(0xFF8C5308);
  static const Color warningSurface = Color(0xFFFDF3E3);
  static const Color warningBorder = Color(0xFFF2CF9B);

  static const Color error = Color(0xFFC84C43);
  static const Color errorSurface = Color(0xFFFBECEB);
  static const Color errorBorder = Color(0xFFEAB5B1);

  static const Color info = Color(0xFF547B9A);
  static const Color infoSurface = Color(0xFFEEF3F7);
  static const Color infoBorder = Color(0xFFC5D5E2);
}

/// Atmospheric gradients aligned with `docs/product/DESIGN_TOKEN.md`.
abstract final class FreshlyGradients {
  static const LinearGradient atmosphere = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.28, 0.58, 1.0],
    colors: [
      Color(0xFF9AB8A2),
      Color(0xFFCDE0D1),
      Color(0xFFEAF2EC),
      Color(0xFFF7F5EF),
    ],
  );
}

/// 4px-based spacing scale aligned with `docs/product/DESIGN_TOKEN.md`.
abstract final class FreshlySpacing {
  static const double s1 = 4.0;
  static const double s2 = 8.0;
  static const double s3 = 12.0;
  static const double s4 = 16.0;
  static const double s5 = 20.0;
  static const double s6 = 24.0;
  static const double s8 = 32.0;
  static const double s10 = 40.0;
  static const double s12 = 48.0;
  static const double s16 = 64.0;
}

/// Border radius tokens aligned with `docs/product/DESIGN_TOKEN.md`.
abstract final class FreshlyRadii {
  static const double pill = 9999.0;
  static const double controlSm = 10.0;
  static const double control = 14.0;
  static const double inset = 18.0;
  static const double card = 24.0;
  static const double hero = 28.0;

  // Backward-compatible aliases matching `--radius-dialog` and `--radius-container`.
  static const double dialog = hero;
  static const double container = hero;

  static const BorderRadius pillRadius =
      BorderRadius.all(Radius.circular(pill));
  static const BorderRadius controlSmRadius =
      BorderRadius.all(Radius.circular(controlSm));
  static const BorderRadius controlRadius =
      BorderRadius.all(Radius.circular(control));
  static const BorderRadius insetRadius =
      BorderRadius.all(Radius.circular(inset));
  static const BorderRadius cardRadius =
      BorderRadius.all(Radius.circular(card));
  static const BorderRadius heroRadius =
      BorderRadius.all(Radius.circular(hero));
  static const BorderRadius dialogRadius = heroRadius;
  static const BorderRadius containerRadius = heroRadius;
}

/// Border and soft diffused botanical shadow tokens aligned with `docs/product/DESIGN_TOKEN.md`.
abstract final class FreshlyElevation {
  static const double borderWidth = 1.0;

  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x12174C3C), // rgba(23, 76, 60, 0.07)
      blurRadius: 30.0,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> pillShadow = [
    BoxShadow(
      color: Color(0x1F174C3C), // rgba(23, 76, 60, 0.12)
      blurRadius: 30.0,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> popoverShadow = [
    BoxShadow(
      color: Color(0x291E2823), // rgba(30, 40, 35, 0.16)
      blurRadius: 40.0,
      offset: Offset(0, 16),
    ),
  ];
}

/// Font families aligned with `docs/product/DESIGN_TOKEN.md`.
abstract final class FreshlyTypography {
  static const String displayFont = 'Manrope';
  static const String bodyFont = 'Inter';
  static const String monoFont = 'IBM Plex Mono';

  static const List<String> displayFallback = ['sans-serif'];
  static const List<String> bodyFallback = ['sans-serif'];
  static const List<String> monoFallback = ['monospace'];

  static TextStyle mono({
    double fontSize = 13.0,
    FontWeight fontWeight = FontWeight.w400,
    Color color = FreshlyColors.textSecondary,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: monoFont,
      fontFamilyFallback: monoFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

/// Visual status category for expiry / freshness badges.
enum FreshlyStatusTone {
  fresh,
  expiringSoon,
  expired,
  unknown,
}

/// Paired accessible badge styling (foreground, surface, border, icon, label).
@immutable
class StatusBadgeStyle {
  const StatusBadgeStyle({
    required this.tone,
    required this.label,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
  });

  final FreshlyStatusTone tone;
  final String label;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;

  /// Maps simplified status labels (`FRESH`, `EXPIRING_SOON`, `EXPIRED`, `UNKNOWN`)
  /// and backend `ExpiryPriority` values (`NORMAL`, `CONSUME_SOON`, `URGENT_ATTENTION`, `UNKNOWN`)
  /// to deterministic accessible badge tokens.
  static StatusBadgeStyle fromCode(String? rawStatus) {
    final normalized = (rawStatus ?? 'UNKNOWN').trim().toUpperCase();
    switch (normalized) {
      case 'NORMAL':
      case 'FRESH':
        return const StatusBadgeStyle(
          tone: FreshlyStatusTone.fresh,
          label: 'Normal',
          foregroundColor: FreshlyColors.success,
          backgroundColor: FreshlyColors.successSurface,
          borderColor: FreshlyColors.successBorder,
          icon: Icons.check_circle_outline,
        );
      case 'CONSUME_SOON':
      case 'EXPIRING_SOON':
        return const StatusBadgeStyle(
          tone: FreshlyStatusTone.expiringSoon,
          label: 'Consume Soon',
          foregroundColor: FreshlyColors.warningText,
          backgroundColor: FreshlyColors.warningSurface,
          borderColor: FreshlyColors.warningBorder,
          icon: Icons.schedule,
        );
      case 'URGENT_ATTENTION':
      case 'EXPIRED':
        return const StatusBadgeStyle(
          tone: FreshlyStatusTone.expired,
          label: 'Urgent Attention',
          foregroundColor: FreshlyColors.error,
          backgroundColor: FreshlyColors.errorSurface,
          borderColor: FreshlyColors.errorBorder,
          icon: Icons.warning_amber_rounded,
        );
      case 'UNKNOWN':
      default:
        // Unknown is an explicit, valid state — never treated as Normal or safe.
        return const StatusBadgeStyle(
          tone: FreshlyStatusTone.unknown,
          label: 'Unknown',
          foregroundColor: FreshlyColors.info,
          backgroundColor: FreshlyColors.infoSurface,
          borderColor: FreshlyColors.infoBorder,
          icon: Icons.help_outline,
        );
    }
  }
}

/// Custom `ThemeExtension` carrying Botanical Bento tokens not covered by Material `ColorScheme`.
@immutable
class FreshlyColorsExtension extends ThemeExtension<FreshlyColorsExtension> {
  const FreshlyColorsExtension({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    this.ink = FreshlyColors.ink,
    this.accentHover = FreshlyColors.accentHover,
    this.glassSurface = FreshlyColors.glassSurface,
    this.glassBorder = FreshlyColors.glassBorder,
  });

  static const FreshlyColorsExtension light = FreshlyColorsExtension(
    primary: FreshlyColors.primary,
    secondary: FreshlyColors.secondary,
    accent: FreshlyColors.accent,
    background: FreshlyColors.background,
    surface: FreshlyColors.surface,
    surfaceMuted: FreshlyColors.surfaceMuted,
    border: FreshlyColors.border,
    textPrimary: FreshlyColors.textPrimary,
    textSecondary: FreshlyColors.textSecondary,
    success: FreshlyColors.success,
    warning: FreshlyColors.warning,
    error: FreshlyColors.error,
    info: FreshlyColors.info,
    ink: FreshlyColors.ink,
    accentHover: FreshlyColors.accentHover,
    glassSurface: FreshlyColors.glassSurface,
    glassBorder: FreshlyColors.glassBorder,
  );

  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;
  final Color ink;
  final Color accentHover;
  final Color glassSurface;
  final Color glassBorder;

  @override
  FreshlyColorsExtension copyWith({
    Color? primary,
    Color? secondary,
    Color? accent,
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
    Color? ink,
    Color? accentHover,
    Color? glassSurface,
    Color? glassBorder,
  }) {
    return FreshlyColorsExtension(
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      accent: accent ?? this.accent,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
      ink: ink ?? this.ink,
      accentHover: accentHover ?? this.accentHover,
      glassSurface: glassSurface ?? this.glassSurface,
      glassBorder: glassBorder ?? this.glassBorder,
    );
  }

  @override
  FreshlyColorsExtension lerp(
    covariant ThemeExtension<FreshlyColorsExtension>? other,
    double t,
  ) {
    if (other is! FreshlyColorsExtension) return this;
    return FreshlyColorsExtension(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      secondary: Color.lerp(secondary, other.secondary, t) ?? secondary,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceMuted:
          Color.lerp(surfaceMuted, other.surfaceMuted, t) ?? surfaceMuted,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary:
          Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      error: Color.lerp(error, other.error, t) ?? error,
      info: Color.lerp(info, other.info, t) ?? info,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      accentHover:
          Color.lerp(accentHover, other.accentHover, t) ?? accentHover,
      glassSurface:
          Color.lerp(glassSurface, other.glassSurface, t) ?? glassSurface,
      glassBorder:
          Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
    );
  }
}

extension FreshlyThemeContext on BuildContext {
  FreshlyColorsExtension get freshlyColors =>
      Theme.of(this).extension<FreshlyColorsExtension>() ??
      FreshlyColorsExtension.light;
}
