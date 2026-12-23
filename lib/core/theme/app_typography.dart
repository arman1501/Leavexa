// ─────────────────────────────────────────────────────────────────────────────
//  app_typography.dart  –  Leavexa Centralized Typography System
//  Single unified typography identity for the entire Leavexa application.
//  Primary font: Inter
//  Bangla font & fallback: Noto Sans Bengali
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

class AppTypography {
  AppTypography._();

  /// Canonical fallback font family chain.
  /// When Bangla characters appear, Flutter gracefully resolves them
  /// using Noto Sans Bengali.
  static const List<String> bengaliFallbacks = [
    'Noto Sans Bengali',
    'NotoSansBengali',
    'sans-serif',
  ];

  // ── Core Font Builder ──────────────────────────────────────────────────────

  /// Universal builder returning an [Inter] styled [TextStyle] with
  /// [Noto Sans Bengali] fallback and consistent line-height.
  static TextStyle inter({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
  }) {
    return TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: bengaliFallbacks,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontStyle: fontStyle,
      decoration: decoration,
      decorationColor: decorationColor,
    );
  }

  /// Inherited Theme TextStyle without hardcoded fontFamily.
  /// Inherits fontFamily directly from ThemeData.
  static TextStyle themeInherited({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
  }) =>
      TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
        decoration: decoration,
        decorationColor: decorationColor,
      );

  // ── Typography Scale Hierarchy ─────────────────────────────────────────────

  /// Display (30px, w600) – For hero metrics or prominent landing headlines.
  static TextStyle display({
    double? fontSize = 30,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.25,
    double? letterSpacing = -0.5,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Screen Title (24px, w600) – Top-level page titles.
  static TextStyle screenTitle({
    double? fontSize = 24,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.3,
    double? letterSpacing = -0.3,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Section Title (20px, w600) – Main section headers and modal titles.
  static TextStyle sectionTitle({
    double? fontSize = 20,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.35,
    double? letterSpacing = -0.2,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Card Title (17px, w600) – Card headlines and list-item titles.
  static TextStyle cardTitle({
    double? fontSize = 17,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.35,
    double? letterSpacing = -0.1,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Title Medium (16px, w600) – Dialog subheadings, filter labels, tab headers.
  static TextStyle titleMedium({
    double? fontSize = 16,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.4,
    double? letterSpacing = 0.0,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Body Large (16px, w400) – Primary body paragraphs and long text.
  static TextStyle bodyLarge({
    double? fontSize = 16,
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
    double? height = 1.5,
    double? letterSpacing = 0.0,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
        decoration: decoration,
        decorationColor: decorationColor,
      );

  /// Body Medium (14px, w400) – Standard descriptive text, inputs, list subtitles.
  static TextStyle bodyMedium({
    double? fontSize = 14,
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
    double? height = 1.45,
    double? letterSpacing = 0.0,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
        decoration: decoration,
        decorationColor: decorationColor,
      );

  /// Body Small (13px, w400) – Compact descriptions, secondary details.
  static TextStyle bodySmall({
    double? fontSize = 13,
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
    double? height = 1.4,
    double? letterSpacing = 0.0,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
        decoration: decoration,
        decorationColor: decorationColor,
      );

  /// Label Large (14px, w500) – Form field labels, interactive elements.
  static TextStyle labelLarge({
    double? fontSize = 14,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
    double? height = 1.4,
    double? letterSpacing = 0.1,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Label Medium (13px, w500) – Secondary labels, filter chips, pill text.
  static TextStyle labelMedium({
    double? fontSize = 13,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
    double? height = 1.35,
    double? letterSpacing = 0.1,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Label Small (12px, w500) – Micro labels, status chips, bottom bar labels.
  static TextStyle labelSmall({
    double? fontSize = 12,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
    double? height = 1.35,
    double? letterSpacing = 0.1,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Caption (12px, w400) – Timestamps, helper notes, footer text.
  static TextStyle caption({
    double? fontSize = 12,
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
    double? height = 1.4,
    double? letterSpacing = 0.2,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? decorationColor,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
        decoration: decoration,
        decorationColor: decorationColor,
      );

  /// Button (15px, w500/w600) – Primary, outlined, and text action buttons.
  static TextStyle button({
    double? fontSize = 15,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.3,
    double? letterSpacing = 0.2,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Navigation (12px, w500) – Bottom navigation bar item labels.
  static TextStyle navigation({
    double? fontSize = 12,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
    double? height = 1.3,
    double? letterSpacing = 0.1,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Overline / Micro (11px, w500) – Section headers in uppercase, micro tags.
  static TextStyle overline({
    double? fontSize = 11,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
    double? height = 1.3,
    double? letterSpacing = 0.5,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Badge (11px, w600) – Compact status badges and count indicators.
  static TextStyle badge({
    double? fontSize = 11,
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
    double? height = 1.25,
    double? letterSpacing = 0.1,
  }) =>
      inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  // ── Material 3 TextTheme Builder ───────────────────────────────────────────

  /// Generates the complete Material 3 [TextTheme] adhering to the Leavexa
  /// Inter + Noto Sans Bengali typography system.
  static TextTheme buildTextTheme({
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    return TextTheme(
      displayLarge: display(color: primaryColor),
      displayMedium: display(color: primaryColor, fontSize: 26),
      displaySmall: screenTitle(color: primaryColor),
      headlineLarge: screenTitle(color: primaryColor),
      headlineMedium: sectionTitle(color: primaryColor),
      headlineSmall: cardTitle(color: primaryColor),
      titleLarge: cardTitle(color: primaryColor),
      titleMedium: titleMedium(color: primaryColor),
      titleSmall: labelLarge(color: primaryColor),
      bodyLarge: bodyLarge(color: primaryColor),
      bodyMedium: bodyMedium(color: primaryColor),
      bodySmall: bodySmall(color: secondaryColor),
      labelLarge: button(color: primaryColor),
      labelMedium: labelMedium(color: secondaryColor),
      labelSmall: labelSmall(color: secondaryColor),
    );
  }
}
