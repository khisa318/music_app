import 'package:flutter/material.dart';

class ImmersivePalette {
  const ImmersivePalette._();

  static Color? fromColors(Iterable<Color> colors) {
    Color? best;
    var bestSpread = 0.04;

    for (final color in colors) {
      final spread = _channelSpread(color);
      if (spread > bestSpread) {
        best = color;
        bestSpread = spread;
      }
    }

    if (best == null) return null;

    final hsl = HSLColor.fromColor(best);
    return HSLColor.fromAHSL(
      1,
      hsl.hue,
      hsl.saturation.clamp(0.58, 0.90).toDouble(),
      hsl.lightness.clamp(0.55, 0.68).toDouble(),
    ).toColor();
  }

  static Color resolve({
    required Color userAccent,
    Color? artworkAccent,
    bool artworkAccentEnabled = false,
    bool adaptiveColorEnabled = false,
  }) {
    if (adaptiveColorEnabled) return userAccent;
    if (artworkAccentEnabled && artworkAccent != null) return artworkAccent;
    return userAccent;
  }

  static double _channelSpread(Color color) {
    final channels = <double>[color.r, color.g, color.b];
    var lowest = channels.first;
    var highest = channels.first;

    for (final channel in channels.skip(1)) {
      if (channel < lowest) lowest = channel;
      if (channel > highest) highest = channel;
    }

    return highest - lowest;
  }
}
