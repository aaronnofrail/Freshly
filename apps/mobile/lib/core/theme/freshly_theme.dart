import 'package:flutter/material.dart';

import 'freshly_motion.dart';
import 'freshly_tokens.dart';

/// Builds the Freshly Material 3 light theme using Botanical Bento tokens.
ThemeData buildFreshlyTheme() {
  const colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: FreshlyColors.primary,
    onPrimary: FreshlyColors.textOnPrimary,
    primaryContainer: FreshlyColors.primaryLight,
    onPrimaryContainer: FreshlyColors.primary,
    secondary: FreshlyColors.secondary,
    onSecondary: FreshlyColors.textPrimary,
    secondaryContainer: FreshlyColors.surfaceMuted,
    onSecondaryContainer: FreshlyColors.textPrimary,
    tertiary: FreshlyColors.accent,
    onTertiary: FreshlyColors.textPrimary,
    tertiaryContainer: FreshlyColors.accentSoft,
    onTertiaryContainer: FreshlyColors.warningText,
    error: FreshlyColors.error,
    onError: FreshlyColors.textOnPrimary,
    errorContainer: FreshlyColors.errorSurface,
    onErrorContainer: FreshlyColors.error,
    surface: FreshlyColors.surface,
    onSurface: FreshlyColors.textPrimary,
    onSurfaceVariant: FreshlyColors.textSecondary,
    outline: FreshlyColors.border,
    outlineVariant: FreshlyColors.border,
    shadow: FreshlyColors.ink,
    scrim: Color(0x661E2823),
    inverseSurface: FreshlyColors.ink,
    onInverseSurface: FreshlyColors.surface,
    inversePrimary: FreshlyColors.secondary,
  );

  const textTheme = TextTheme(
    displaySmall: TextStyle(
      fontFamily: FreshlyTypography.displayFont,
      fontFamilyFallback: FreshlyTypography.displayFallback,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      color: FreshlyColors.textPrimary,
      letterSpacing: -0.6,
      height: 1.15,
    ),
    headlineMedium: TextStyle(
      fontFamily: FreshlyTypography.displayFont,
      fontFamilyFallback: FreshlyTypography.displayFallback,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: FreshlyColors.textPrimary,
      letterSpacing: -0.4,
      height: 1.2,
    ),
    headlineSmall: TextStyle(
      fontFamily: FreshlyTypography.displayFont,
      fontFamilyFallback: FreshlyTypography.displayFallback,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: FreshlyColors.textPrimary,
      letterSpacing: -0.2,
      height: 1.25,
    ),
    titleLarge: TextStyle(
      fontFamily: FreshlyTypography.displayFont,
      fontFamilyFallback: FreshlyTypography.displayFallback,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: FreshlyColors.textPrimary,
      height: 1.3,
    ),
    titleMedium: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: FreshlyColors.textPrimary,
      height: 1.35,
    ),
    titleSmall: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: FreshlyColors.textPrimary,
      height: 1.35,
    ),
    bodyLarge: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      color: FreshlyColors.textPrimary,
      height: 1.5,
    ),
    bodyMedium: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: FreshlyColors.textPrimary,
      height: 1.45,
    ),
    bodySmall: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: FreshlyColors.textSecondary,
      height: 1.4,
    ),
    labelLarge: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: FreshlyColors.textPrimary,
    ),
    labelMedium: TextStyle(
      fontFamily: FreshlyTypography.bodyFont,
      fontFamilyFallback: FreshlyTypography.bodyFallback,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: FreshlyColors.textSecondary,
    ),
    labelSmall: TextStyle(
      fontFamily: FreshlyTypography.monoFont,
      fontFamilyFallback: FreshlyTypography.monoFallback,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: FreshlyColors.textSecondary,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: FreshlyColors.background,
    textTheme: textTheme,
    extensions: const [FreshlyColorsExtension.light],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _FreshlyPopPageTransitionsBuilder(),
        TargetPlatform.fuchsia: _FreshlyPopPageTransitionsBuilder(),
        TargetPlatform.iOS: _FreshlyPopPageTransitionsBuilder(),
        TargetPlatform.linux: _FreshlyPopPageTransitionsBuilder(),
        TargetPlatform.macOS: _FreshlyPopPageTransitionsBuilder(),
        TargetPlatform.windows: _FreshlyPopPageTransitionsBuilder(),
      },
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: FreshlyColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: FreshlyTypography.displayFont,
        fontFamilyFallback: FreshlyTypography.displayFallback,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: FreshlyColors.textPrimary,
      ),
    ),
    cardTheme: const CardThemeData(
      color: FreshlyColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: FreshlyRadii.cardRadius,
        side: BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: FreshlyColors.border,
      thickness: FreshlyElevation.borderWidth,
      space: FreshlySpacing.s4,
    ),
    iconTheme: const IconThemeData(
      color: FreshlyColors.textPrimary,
      size: 22,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: FreshlyColors.surface,
      contentPadding: EdgeInsets.symmetric(
        horizontal: FreshlySpacing.s4,
        vertical: FreshlySpacing.s3,
      ),
      labelStyle: TextStyle(
        color: FreshlyColors.textSecondary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: TextStyle(
        color: FreshlyColors.textSecondary,
        fontSize: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: BorderSide(
          color: FreshlyColors.primary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: BorderSide(
          color: FreshlyColors.error,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: BorderSide(
          color: FreshlyColors.error,
          width: 1.5,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: FreshlyColors.primary,
        foregroundColor: FreshlyColors.textOnPrimary,
        disabledBackgroundColor: FreshlyColors.border,
        disabledForegroundColor: FreshlyColors.textSecondary,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: FreshlySpacing.s5,
          vertical: FreshlySpacing.s3,
        ),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: FreshlyTypography.bodyFont,
          fontFamilyFallback: FreshlyTypography.bodyFallback,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: FreshlyColors.primary,
        foregroundColor: FreshlyColors.textOnPrimary,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: FreshlySpacing.s5,
          vertical: FreshlySpacing.s3,
        ),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: FreshlyColors.primary,
        backgroundColor: FreshlyColors.surface,
        side: const BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: FreshlySpacing.s5,
          vertical: FreshlySpacing.s3,
        ),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: FreshlyTypography.bodyFont,
          fontFamilyFallback: FreshlyTypography.bodyFallback,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: FreshlyColors.primary,
        minimumSize: const Size(0, 44),
        shape: const StadiumBorder(),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: FreshlyColors.surface,
      selectedColor: FreshlyColors.primaryLight,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: FreshlyColors.textPrimary,
      ),
      side: BorderSide(
        color: FreshlyColors.border,
        width: FreshlyElevation.borderWidth,
      ),
      shape: StadiumBorder(),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: FreshlyColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: FreshlyRadii.heroRadius,
        side: BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: FreshlyColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FreshlyRadii.card),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: FreshlyColors.surface,
      indicatorColor: FreshlyColors.primaryLight,
      indicatorShape: const StadiumBorder(),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: FreshlyTypography.bodyFont,
          fontFamilyFallback: FreshlyTypography.bodyFallback,
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? FreshlyColors.primary : FreshlyColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? FreshlyColors.primary : FreshlyColors.textSecondary,
        );
      }),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: FreshlyColors.ink,
      contentTextStyle: TextStyle(color: FreshlyColors.surface),
    ),
  );
}

class _FreshlyPopPageTransitionsBuilder extends PageTransitionsBuilder {
  const _FreshlyPopPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.of(context).disableAnimations) return child;

    final scale = Tween<double>(
      begin: FreshlyMotion.routeScaleBegin,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: animation,
        curve: FreshlyMotion.popCurve,
        reverseCurve: FreshlyMotion.settleCurve,
      ),
    );

    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(scale: scale, child: child),
    );
  }
}
