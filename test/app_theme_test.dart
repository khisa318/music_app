import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:music_app/core/constants/app_colors.dart';
import 'package:music_app/core/immersive/immersive_tokens.dart';
import 'package:music_app/core/theme/app_theme.dart';

const Color _pink = Color(0xFFFF4FE3);
const Color _gold = Color(0xFFB8860B);

Color _accentOf(ThemeData theme) => theme.extension<MusiXAccent>()!.color;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppTheme uses monochrome controls', () {
    test('the light theme ignores the selected accent', () {
      final theme = AppTheme.lightTheme(_pink);

      expect(theme.primaryColor, Colors.white);
      expect(theme.colorScheme.primary, Colors.white);
      expect(_accentOf(theme), Colors.white);
    });

    test('the dark theme ignores the selected accent', () {
      final theme = AppTheme.darkTheme(_pink);

      expect(theme.primaryColor, Colors.white);
      expect(theme.colorScheme.primary, Colors.white);
      expect(_accentOf(theme), Colors.white);
    });

    test('the app background palette is pure black and white', () {
      expect(MainScreenColors.darkBackgroundColor, Colors.black);
      expect(MainScreenColors.darkTextColor, Colors.white);
    });

    test('the scaffold is transparent so the animated background shows', () {
      final light = AppTheme.lightTheme(_pink);
      final dark = AppTheme.darkTheme(_pink);

      // The app-wide black backdrop is painted behind transparent scaffolds.
      expect(light.scaffoldBackgroundColor, Colors.transparent);
      expect(dark.scaffoldBackgroundColor, Colors.transparent);

      // The app-bar surfaces are deliberately left alone: a bar stays readable
      // over the moving background.
      expect(
        light.appBarTheme.backgroundColor,
        MainScreenColors.lightSurfaceColor,
      );
      expect(
        dark.appBarTheme.backgroundColor,
        MainScreenColors.darkSurfaceColor,
      );
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
    });
  });

  group('Immersive theme', () {
    const accent = Color(0xFFFF4F7B);

    test(
      'immersive theme forces white controls regardless of saved accent',
      () {
        expect(MainScreenColors.secondaryPink, Colors.white);
        final theme = AppTheme.immersiveDarkTheme(accent);

        expect(theme.colorScheme.primary, Colors.white);
        expect(theme.extension<MusiXAccent>()!.color, Colors.white);
      },
    );

    test('dark immersive theme uses black chrome and Inter type', () {
      final theme = AppTheme.immersiveDarkTheme(accent);

      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.colorScheme.primary, Colors.white);
      expect(theme.colorScheme.surface, ImmersiveTokens.page);
      expect(theme.appBarTheme.backgroundColor, Colors.transparent);
      expect(theme.dialogTheme.backgroundColor, ImmersiveTokens.raisedSurface);
      expect(
        theme.textTheme.bodyLarge?.fontFamily,
        startsWith(ImmersiveTokens.fontFamily),
      );
      expect(theme.extension<MusiXAccent>()!.color, Colors.white);
    });

    test('immersive theme remains dark with readable text contrast', () {
      final theme = AppTheme.immersiveDarkTheme(accent);

      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.onSurface, ImmersiveTokens.textPrimary);
      expect(theme.textTheme.bodyMedium?.color, ImmersiveTokens.textSecondary);
    });
  });

  group('MusiXAccent', () {
    test('copyWith replaces the colour it is given', () {
      expect(const MusiXAccent(_pink).copyWith(color: _gold).color, _gold);
    });

    test('copyWith with no colour keeps the one it had', () {
      expect(const MusiXAccent(_pink).copyWith().color, _pink);
    });

    test('lerp travels from one accent to the other', () {
      final midway = const MusiXAccent(
        _pink,
      ).lerp(const MusiXAccent(_gold), 0.5);

      expect(midway.color, isNot(_pink));
      expect(midway.color, isNot(_gold));
    });

    test('lerp pins the ends', () {
      const start = MusiXAccent(_pink);
      const end = MusiXAccent(_gold);

      expect(start.lerp(end, 0).color, _pink);
      expect(start.lerp(end, 1).color, _gold);
    });

    test('lerp with something that is not an accent changes nothing', () {
      expect(const MusiXAccent(_pink).lerp(null, 0.5).color, _pink);
    });
  });

  group('context.accentColor', () {
    testWidgets('reads the accent off the surrounding theme', (tester) async {
      late Color resolved;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(_gold),
          home: Builder(
            builder: (context) {
              resolved = context.accentColor;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved, Colors.white);
    });

    testWidgets('falls back to the app default when a theme has none', (
      tester,
    ) async {
      late Color resolved;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              resolved = context.accentColor;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved, Colors.white);
    });
  });
}
