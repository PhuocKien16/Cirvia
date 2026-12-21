import 'package:flutter/material.dart';

/// Cirvia Design System 2.0 spacing scale.
abstract final class CirviaSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Cirvia Design System 2.0 corner radii.
abstract final class CirviaRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

/// Cirvia brand constants and paired semantic colors for every Flutter feature.
abstract final class CommunityTheme {
  static const primaryColor = Color(0xFF2563EB);
  static const primaryDarkColor = Color(0xFF1D4ED8);
  static const primarySoft = Color(0xFFDBEAFE);
  static const primaryTint = Color(0xFFEFF6FF);
  static const coverHighlight = Color(0xFF93C5FD);
  static const backgroundColor = Color(0xFFF8FAFC);
  static const elevatedSurfaceColor = Color(0xFFF1F5F9);
  static const receivedMessageColor = Color(0xFFF1F5F9);
  static const surfaceColor = Color(0xFFFFFFFF);
  static const textPrimaryColor = Color(0xFF0F172A);
  static const textSupportingColor = Color(0xFF334155);
  static const textSecondaryColor = Color(0xFF64748B);
  static const textMutedColor = Color(0xFF94A3B8);
  static const borderColor = Color(0xFFE2E8F0);
  static const inputBorderColor = Color(0xFFCBD5E1);
  static const destructiveColor = Color(0xFFDC2626);
  static const borderSoftColor = Color(0xFFF1F5F9);
  static const dividerColor = borderColor;
  static const errorColor = Color(0xFFEF4444);
  static const errorBackgroundColor = Color(0xFFFEF2F2);
  static const errorBorderColor = Color(0xFFFECACA);
  static const warningColor = Color(0xFFD97706);
  static const warningBackgroundColor = Color(0xFFFFFBEB);
  static const warningBorderColor = Color(0xFFFDE68A);
  static const brandBlue = primaryColor;
  static const brandDark = primaryDarkColor;
  static const onBrand = Colors.white;
  static const dangerFill = Color(0xFFDC2626);
  static const mediaCanvas = Color(0xFF0B1120);

  static CommunityColors of(BuildContext context) =>
      colors(Theme.of(context).brightness);
  static CommunityColors colors(Brightness brightness) =>
      brightness == Brightness.dark
          ? const CommunityColors(true)
          : const CommunityColors(false);

  // Scopes keep their layout choices, and inherit the global color scheme.
  static ThemeData scoped(ThemeData parent) => parent;
}

@immutable
class CommunityColors {
  final bool dark;
  const CommunityColors(this.dark);

  Color get primaryColor =>
      dark ? const Color(0xFF60A5FA) : CommunityTheme.primaryColor;
  Color get primaryDarkColor =>
      dark ? const Color(0xFF93C5FD) : CommunityTheme.primaryDarkColor;
  Color get primarySoft =>
      dark ? const Color(0xFF1E3A5F) : CommunityTheme.primarySoft;
  Color get primaryTint =>
      dark ? const Color(0xFF172554) : CommunityTheme.primaryTint;
  Color get coverHighlight =>
      dark ? const Color(0xFF1E3A8A) : CommunityTheme.coverHighlight;
  Color get backgroundColor =>
      dark ? const Color(0xFF0B1120) : CommunityTheme.backgroundColor;
  Color get surfaceColor =>
      dark ? const Color(0xFF111827) : CommunityTheme.surfaceColor;
  Color get elevatedSurfaceColor =>
      dark ? const Color(0xFF1E293B) : CommunityTheme.elevatedSurfaceColor;
  Color get receivedMessageColor =>
      dark ? const Color(0xFF1E293B) : CommunityTheme.receivedMessageColor;
  Color get textPrimaryColor =>
      dark ? const Color(0xFFF8FAFC) : CommunityTheme.textPrimaryColor;
  Color get textSupportingColor =>
      dark ? const Color(0xFFE2E8F0) : CommunityTheme.textSupportingColor;
  Color get textSecondaryColor =>
      dark ? const Color(0xFF94A3B8) : CommunityTheme.textSecondaryColor;
  Color get textMutedColor =>
      dark ? const Color(0xFF64748B) : CommunityTheme.textMutedColor;
  Color get borderColor =>
      dark ? const Color(0xFF1F2937) : CommunityTheme.borderColor;
  Color get inputBorderColor =>
      dark ? const Color(0xFF334155) : CommunityTheme.inputBorderColor;
  Color get borderSoftColor =>
      dark ? const Color(0xFF1E293B) : CommunityTheme.borderSoftColor;
  Color get dividerColor => borderColor;
  Color get destructiveColor =>
      dark ? const Color(0xFFFCA5A5) : CommunityTheme.destructiveColor;
  Color get errorColor =>
      dark ? const Color(0xFFFCA5A5) : CommunityTheme.errorColor;
  Color get errorBackgroundColor =>
      dark ? const Color(0xFF3B151E) : CommunityTheme.errorBackgroundColor;
  Color get errorBorderColor =>
      dark ? const Color(0xFF7F1D1D) : CommunityTheme.errorBorderColor;
  Color get warningColor =>
      dark ? const Color(0xFFFCD34D) : CommunityTheme.warningColor;
  Color get warningBackgroundColor =>
      dark ? const Color(0xFF2D210B) : CommunityTheme.warningBackgroundColor;
  Color get warningBorderColor =>
      dark ? const Color(0xFF78350F) : CommunityTheme.warningBorderColor;
}
