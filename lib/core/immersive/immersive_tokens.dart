import 'package:flutter/material.dart';

class ImmersiveTokens {
  ImmersiveTokens._();

  static const Color page = Color(0xFF000000);
  static const Color raisedSurface = Color(0xFF1C1C1E);
  static const Color glassFill = Color(0xE02C2C2C);
  static const Color glassTint = Color(0x6B1C1C1E);
  static const Color glassTintLarge = Color(0x991C1C1E);
  static const Color glassEdge = Color(0x1FFFFFFF);
  static const Color separator = Color(0x1AFFFFFF);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0x99FFFFFF);
  static const Color textTertiary = Color(0x61FFFFFF);
  static const Color accent = Color(0xFFFFFFFF);
  static const Color destructive = Color(0xFFFF453A);
  static const Color lightPrimaryText = Color(0xFF121212);
  static const Color lightSecondaryText = Color(0xFF6E6E73);
  static const Color lightTertiaryText = Color(0xFFA1A1A6);
  static const Color lightRaisedSurface = Color(0xFFF2F2F7);
  static const Color lightGlassFill = Color(0xFFFFFFFF);
  static const Color lightSubtleBorder = Color(0xFFD1D1D6);

  static const double coverSmallRadius = 6;
  static const double coverMediumRadius = 10;
  static const double coverLargeRadius = 14;
  static const double cardRadius = 14;
  static const double buttonRadius = 14;

  static const double gutter = 20;
  static const double rowHeight = 60;
  static const double bottomChrome = 170;
  static const double tabBarMaxWidth = 440;
  static const double tabPillInset = 6;
  static const double tabIconSize = 22;
  static const double tabLabelSize = 10;

  static const String fontFamily = 'Inter';
  static const double largeTitleSize = 32;
  static const double largeTitleHeight = 1.1875;
  static const double sectionTitleSize = 22;
  static const double sectionTitleHeight = 1.2727;
  static const double titleSize = 16;
  static const double titleHeight = 1.375;
  static const double bodySize = 16;
  static const double bodyHeight = 1.3125;
  static const double subheadSize = 14;
  static const double subheadHeight = 1.3571;
  static const double captionSize = 12;
  static const double captionHeight = 1.3333;
  static const double lyricSize = 30;
  static const double lyricHeight = 1.2;
  static const TextStyle largeTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    height: 1.1875,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 1.2727,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );
  static const TextStyle headline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    height: 1.25,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 1.3125,
    fontWeight: FontWeight.w400,
    color: textPrimary,
  );
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 1.3125,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );
  static const TextStyle subhead = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 1.3571,
    fontWeight: FontWeight.w400,
    color: textSecondary,
  );
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.3333,
    fontWeight: FontWeight.w400,
    color: textSecondary,
  );
  static const TextStyle lyric = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    height: 1.2,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );

  static const double displaySize = 34;
  static const double headlineSize = 28;

  static Color primaryTextFor(Brightness brightness) =>
      brightness == Brightness.dark ? textPrimary : lightPrimaryText;
  static Color secondaryTextFor(Brightness brightness) =>
      brightness == Brightness.dark ? textSecondary : lightSecondaryText;
  static Color tertiaryTextFor(Brightness brightness) =>
      brightness == Brightness.dark ? textTertiary : lightTertiaryText;
  static Color raisedSurfaceFor(Brightness brightness) =>
      brightness == Brightness.dark ? raisedSurface : lightRaisedSurface;
  static Color glassFillFor(Brightness brightness) =>
      brightness == Brightness.dark ? glassFill : lightGlassFill;
  static Color subtleBorderFor(Brightness brightness) =>
      brightness == Brightness.dark ? separator : lightSubtleBorder;

  static const Duration fadeDuration = Duration(milliseconds: 150);
  static const Duration mediumDuration = Duration(milliseconds: 320);
  static const Duration longDuration = Duration(milliseconds: 420);
  static const Duration tintDuration = Duration(milliseconds: 600);
  static const Duration sheetTintDuration = Duration(milliseconds: 400);
  static const Duration pageDuration = Duration(milliseconds: 380);
  static const Duration reducedMotionDuration = Duration.zero;
}
