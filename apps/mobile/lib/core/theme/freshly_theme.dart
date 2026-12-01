import 'package:flutter/material.dart';

import 'freshly_tokens.dart';

/// Builds the Freshly Material 3 light theme using Botanical Intelligence tokens.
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
    shadow: Color(0xFF1E2823),
    scrim: Color(0x661E2823),
    inverseSurface: FreshlyColors.textPrimary,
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
      height: 1.2,
    ),
    headlineMedium: TextStyle(
      fontFamily: FreshlyTypography.displayFont,
      fontFamilyFallback: FreshlyTypography.displayFallback,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: FreshlyColors.textPrimary,
      height: 1.25,
    ),
    headlineSmall: TextStyle(
      fontFamily: FreshlyTypography.displayFont,
      fontFamilyFallback: FreshlyTypography.displayFallback,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: FreshlyColors.textPrimary,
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
    appBarTheme: const AppBarTheme(
      backgroundColor: FreshlyColors.background,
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
    cardTheme: CardTheme(
      color: FreshlyColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: FreshlyRadii.cardRadius,
        side: const BorderSide(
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
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: FreshlyColors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: FreshlySpacing.s4,
        vertical: FreshlySpacing.s3,
      ),
      labelStyle: const TextStyle(
        color: FreshlyColors.textSecondary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: const TextStyle(
        color: FreshlyColors.textSecondary,
        fontSize: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: const BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: const BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: const BorderSide(
          color: FreshlyColors.primary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: const BorderSide(
          color: FreshlyColors.error,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: FreshlyRadii.controlRadius,
        borderSide: const BorderSide(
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
        shape: const RoundedRectangleBorder(
          borderRadius: FreshlyRadii.controlRadius,
        ),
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
        shape: const RoundedRectangleBorder(
          borderRadius: FreshlyRadii.controlRadius,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: FreshlyColors.primary,
        side: const BorderSide(
          color: FreshlyColors.border,
          width: FreshlyElevation.borderWidth,
        ),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: FreshlySpacing.s4,
          vertical: FreshlySpacing.s3,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: FreshlyRadii.controlRadius,
        ),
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
        shape: const RoundedRectangleBorder(
          borderRadius: FreshlyRadii.controlSmRadius,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: FreshlyColors.surface,
      selectedColor: FreshlyColors.primaryLight,
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: FreshlyColors.textPrimary,
      ),
      side: const BorderSide(
        color: FreshlyColors.border,
        width: FreshlyElevation.borderWidth,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: FreshlyRadii.controlSmRadius,
      ),
    ),
    dialogTheme: const DialogTheme(
      backgroundColor: FreshlyColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: FreshlyRadii.dialogRadius,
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
          top: Radius.circular(FreshlyRadii.container),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: FreshlyColors.surface,
      indicatorColor: FreshlyColors.primaryLight,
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
      backgroundColor: FreshlyColors.textPrimary,
      contentTextStyle: TextStyle(color: FreshlyColors.surface),
    ),
  );
}
