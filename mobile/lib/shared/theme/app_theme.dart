import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'community_theme.dart';

abstract final class AppTheme {
  // Compatibility names for existing consumers. Runtime UI uses of(context).
  static const primaryColor = CommunityTheme.brandBlue;
  static const primaryDarkColor = CommunityTheme.brandDark;
  static const secondaryColor = primaryDarkColor;
  static const mintBackground = CommunityTheme.primaryTint;
  static const backgroundColor = CommunityTheme.backgroundColor;
  static const surfaceColor = CommunityTheme.surfaceColor;
  static const textPrimaryColor = CommunityTheme.textPrimaryColor;
  static const textSecondaryColor = CommunityTheme.textSecondaryColor;
  static const borderColor = CommunityTheme.borderColor;
  static const dividerColor = CommunityTheme.dividerColor;
  static const errorColor = CommunityTheme.errorColor;

  static CommunityColors of(BuildContext context) => CommunityTheme.of(context);
  static ThemeData get lightTheme => _theme(Brightness.light);
  static ThemeData get darkTheme => _theme(Brightness.dark);

  static SystemUiOverlayStyle overlay(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor:
            CommunityTheme.colors(brightness).backgroundColor,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark);
  }

  static ThemeData _theme(Brightness brightness) {
    final c = CommunityTheme.colors(brightness);
    final base = ThemeData(useMaterial3: true, brightness: brightness);
    final scheme =
        ColorScheme.fromSeed(seedColor: primaryColor, brightness: brightness)
            .copyWith(
                primary: c.primaryColor,
                onPrimary: brightness == Brightness.dark
                    ? c.backgroundColor
                    : Colors.white,
                primaryContainer: c.primarySoft,
                onPrimaryContainer: c.primaryDarkColor,
                secondary: c.primaryDarkColor,
                secondaryContainer: c.primaryTint,
                onSecondaryContainer: c.textPrimaryColor,
                surface: c.surfaceColor,
                onSurface: c.textPrimaryColor,
                onSurfaceVariant: c.textSecondaryColor,
                outline: c.inputBorderColor,
                outlineVariant: c.borderColor,
                error: c.destructiveColor,
                errorContainer: c.errorBackgroundColor,
                onErrorContainer: c.destructiveColor);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    final actionStyle = FilledButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: CommunityTheme.onBrand,
        disabledBackgroundColor: c.borderColor,
        disabledForegroundColor: c.textSecondaryColor,
        minimumSize: const Size(0, 48),
        shape: shape,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600));
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: color, width: width));
    return base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: c.backgroundColor,
        canvasColor: c.surfaceColor,
        dividerColor: c.dividerColor,
        textTheme: base.textTheme.apply(
            bodyColor: c.textPrimaryColor, displayColor: c.textPrimaryColor),
        iconTheme: IconThemeData(color: c.textSecondaryColor),
        appBarTheme: AppBarTheme(
            backgroundColor: c.surfaceColor,
            foregroundColor: c.textPrimaryColor,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            systemOverlayStyle: overlay(brightness),
            centerTitle: true,
            titleTextStyle: TextStyle(
                color: c.textPrimaryColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: -.2)),
        cardTheme: CardThemeData(
            color: c.surfaceColor,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                    color: c.dark ? c.borderColor : c.borderSoftColor))),
        filledButtonTheme: FilledButtonThemeData(style: actionStyle),
        elevatedButtonTheme: ElevatedButtonThemeData(
            style: actionStyle.copyWith(
                elevation: const WidgetStatePropertyAll(0))),
        outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
                foregroundColor: c.primaryColor,
                side: BorderSide(color: c.borderColor),
                minimumSize: const Size(0, 48),
                shape: shape)),
        textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: c.primaryColor)),
        inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: c.surfaceColor,
            hintStyle: TextStyle(color: c.textMutedColor),
            errorStyle: TextStyle(color: c.destructiveColor),
            prefixIconColor: c.textSecondaryColor,
            suffixIconColor: c.textSecondaryColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: border(c.borderColor),
            enabledBorder: border(c.inputBorderColor),
            focusedBorder: border(c.primaryColor, 1.5),
            errorBorder: border(c.destructiveColor),
            focusedErrorBorder: border(c.destructiveColor, 1.5)),
        textSelectionTheme: TextSelectionThemeData(
            cursorColor: c.primaryColor,
            selectionColor: c.primarySoft,
            selectionHandleColor: c.primaryColor),
        progressIndicatorTheme:
            ProgressIndicatorThemeData(color: c.primaryColor),
        popupMenuTheme: PopupMenuThemeData(
            color: c.dark ? c.elevatedSurfaceColor : c.surfaceColor,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: c.borderColor))),
        dialogTheme: DialogThemeData(
            backgroundColor: c.surfaceColor,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20))),
        bottomSheetTheme: BottomSheetThemeData(
            backgroundColor: c.surfaceColor,
            surfaceTintColor: Colors.transparent,
            shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)))),
        snackBarTheme: SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            backgroundColor:
                c.dark ? c.elevatedSurfaceColor : CommunityTheme.mediaCanvas,
            contentTextStyle: const TextStyle(color: Colors.white),
            actionTextColor: const Color(0xFF93C5FD)),
        badgeTheme: const BadgeThemeData(
            backgroundColor: primaryColor, textColor: Colors.white));
  }
}
