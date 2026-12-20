import 'package:flutter/material.dart';

class MainScreenColors {
  static const primaryPurple = Color(0xFFFFFFFF);
  static const secondaryPink = Color(0xFFFFFFFF);
  static const skyBlue = Color(0xFFFFFFFF);
  static const backgroundColor = Color(0xFF000000);
  static const textColor = Color(0xFFFFFFFF);

  static const darkPrimaryPurple = Color(0xFFFFFFFF);
  static const darkSecondaryPink = Color(0xFFFFFFFF);
  static const darkBackgroundColor = Color(0xFF000000);
  static const darkSurfaceColor = Color(0xFF1C1C1E);
  static const darkTextColor = Color(0xFFFFFFFF);
  static const surfaceColor = Color(0xFF2A2A2A);
  static const darkTirtiaryColor = Color(0xFFFFFFFF);

  static const lightPrimaryPurple = Color(0xFFFFFFFF);
  static const lightSecondaryPink = Color(0xFFFFFFFF);
  static const lightBackgroundColor = Color(0xFFF8F1FF);
  static const lightSurfaceColor = Color(0xFFFFFFFF);
  static const lightTextColor = Color(0xFF000000);
  static const lightTirtiaryColor = Color(0xFFFFFFFF);

  static Color getPrimaryColor(bool isDarkMode) =>
      isDarkMode ? darkPrimaryPurple : lightPrimaryPurple;

  static Color getSecondaryColor(bool isDarkMode) =>
      isDarkMode ? darkSecondaryPink : lightSecondaryPink;

  static Color getTirtiaryColor(bool isDarkMode) =>
      isDarkMode ? darkTirtiaryColor : lightTirtiaryColor;

  static Color getBackgroundColor(bool isDarkMode) =>
      isDarkMode ? darkBackgroundColor : lightBackgroundColor;

  static Color getSurfaceColor(bool isDarkMode) =>
      isDarkMode ? darkSurfaceColor : lightSurfaceColor;

  static Color getTextColor(bool isDarkMode) =>
      isDarkMode ? darkTextColor : lightTextColor;
}
