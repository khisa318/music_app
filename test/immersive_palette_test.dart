import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/immersive/immersive_palette.dart';
import 'package:music_app/core/immersive/immersive_tokens.dart';

void main() {
  group('ImmersiveTokens', () {
    test('uses the Immersive black canvas and rose accent', () {
      expect(ImmersiveTokens.page, const Color(0xFF000000));
      expect(ImmersiveTokens.accent, const Color(0xFFFF4F7B));
      expect(ImmersiveTokens.fontFamily, 'Inter');
    });
  });

  group('ImmersivePalette', () {
    test('returns null when no artwork colour has enough chroma', () {
      expect(
        ImmersivePalette.fromColors(const [
          Color(0xFF808080),
          Color(0xFF9A9A9A),
        ]),
        isNull,
      );
    });

    test('lifts the most vivid artwork colour into the accent range', () {
      const mutedBlue = Color(0xFF3E5878);
      const vividMagenta = Color(0xFFB3127A);
      final accent = ImmersivePalette.fromColors(const [
        mutedBlue,
        vividMagenta,
      ]);

      expect(accent, isNotNull);
      final hsl = HSLColor.fromColor(accent!);
      expect(hsl.hue, closeTo(HSLColor.fromColor(vividMagenta).hue, 1));
      expect(hsl.saturation, greaterThanOrEqualTo(0.58));
      expect(hsl.lightness, greaterThanOrEqualTo(0.54));
      expect(hsl.lightness, lessThanOrEqualTo(0.69));
    });

    test('an explicit accent wins over artwork unless artwork is enabled', () {
      const userAccent = Color(0xFFFF4F7B);
      const artworkAccent = Color(0xFF34C759);

      expect(
        ImmersivePalette.resolve(
          userAccent: userAccent,
          artworkAccent: artworkAccent,
        ),
        userAccent,
      );
      expect(
        ImmersivePalette.resolve(
          userAccent: userAccent,
          artworkAccent: artworkAccent,
          artworkAccentEnabled: true,
        ),
        artworkAccent,
      );
      expect(
        ImmersivePalette.resolve(
          userAccent: userAccent,
          artworkAccent: artworkAccent,
          artworkAccentEnabled: true,
          adaptiveColorEnabled: true,
        ),
        userAccent,
      );
    });
  });
}
