import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:cached_network_image/cached_network_image.dart';

class ColorPaletteService {
  static const Color _defaultColor = Color(0xFF1E1E1E);
  static const List<Color> defaultPalette = [
    Color(0xFF3A2A4A),
    Color(0xFF141824),
    Color(0xFF050608),
  ];

  static Future<Color> generatePalette(String imageUrl) async {
    final colors = await generatePaletteColors(imageUrl);
    return colors.first;
  }

  static Future<List<Color>> generatePaletteColors(String imageUrl) async {
    try {
      if (imageUrl.isEmpty) return defaultPalette;

      final ImageProvider provider = _providerFor(imageUrl);
      final ui.Image image = await _resolveImage(provider);
      final int width = image.width;
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      image.dispose();
      if (byteData == null) return defaultPalette;

      final Uint8List pixels = byteData.buffer.asUint8List();
      final List<int> values = await compute(
        _extractPaletteColors,
        _PixelData(pixels, width),
      );
      if (values.isEmpty) return defaultPalette;
      final colors = values.map((v) => Color(v)).toList();
      while (colors.length < 3) {
        colors.add(Color.lerp(colors.last, const Color(0xFF050608), 0.6)!);
      }
      return _normalizePalette(colors);
    } catch (e) {
      debugPrint('Error generating color palette: $e');
      return defaultPalette;
    }
  }

  static List<Color> _normalizePalette(List<Color> colors) {
    final primary = _vivid(colors[0]);
    final secondary = _vivid(colors[1], minSaturation: 0.18);
    final dark = HSLColor.fromColor(
      Color.lerp(secondary, const Color(0xFF08090D), 0.72)!,
    ).withLightness(0.10).toColor();
    return [primary, secondary, dark];
  }

  static Color _vivid(Color color, {double minSaturation = 0.28}) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withSaturation(hsl.saturation.clamp(minSaturation, 0.82))
        .withLightness(hsl.lightness.clamp(0.22, 0.48))
        .toColor();
  }

  static ImageProvider _providerFor(String url) {
    if (url.startsWith('file://') ||
        url.startsWith('/') ||
        url.contains('\\')) {
      String filePath = url;
      if (url.startsWith('file://')) filePath = url.substring(7);
      return ResizeImage(FileImage(File(filePath)), width: 64, height: 64);
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return ResizeImage(
        CachedNetworkImageProvider(url),
        width: 64,
        height: 64,
      );
    }
    throw ArgumentError('Unsupported image URL: $url');
  }

  static Future<ui.Image> _resolveImage(ImageProvider provider) {
    final completer = Completer<ui.Image>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) completer.complete(info.image.clone());
        stream.removeListener(listener);
      },
      onError: (error, stackTrace) {
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  static List<int> _extractPaletteColors(_PixelData data) {
    return _paletteColorsFromRgba(data.pixels);
  }

  static List<int> _paletteColorsFromRgba(Uint8List pixels) {
    if (pixels.length < 4) return [_defaultColor.toARGB32()];

    final counts = <int, int>{};
    final sumR = <int, int>{};
    final sumG = <int, int>{};
    final sumB = <int, int>{};

    for (int i = 0; i < pixels.length; i += 4) {
      final r = pixels[i];
      final g = pixels[i + 1];
      final b = pixels[i + 2];
      final a = pixels[i + 3];
      if (a < 128) continue;
      final brightness = r + g + b;
      if (brightness < 24 || brightness > 735) continue;

      final key = ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3);
      counts[key] = (counts[key] ?? 0) + 1;
      sumR[key] = (sumR[key] ?? 0) + r;
      sumG[key] = (sumG[key] ?? 0) + g;
      sumB[key] = (sumB[key] ?? 0) + b;
    }

    if (counts.isEmpty) return [_defaultColor.toARGB32()];

    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final selected = <int>[];
    for (final entry in entries) {
      final count = entry.value;
      final r = sumR[entry.key]! ~/ count;
      final g = sumG[entry.key]! ~/ count;
      final b = sumB[entry.key]! ~/ count;
      final value = (0xFF000000 | (r << 16) | (g << 8) | b);
      final isDistinct = selected.every((c) => _colorDistance(c, value) > 45);
      if (isDistinct || selected.isEmpty) selected.add(value);
      if (selected.length >= 3) break;
    }
    return selected;
  }

  static int _colorDistance(int a, int b) {
    final ar = (a >> 16) & 0xFF;
    final ag = (a >> 8) & 0xFF;
    final ab = a & 0xFF;
    final br = (b >> 16) & 0xFF;
    final bg = (b >> 8) & 0xFF;
    final bb = b & 0xFF;
    final dr = ar - br;
    final dg = ag - bg;
    final db = ab - bb;
    return (dr * dr + dg * dg + db * db);
  }
}

class _PixelData {
  final Uint8List pixels;
  final int width;
  const _PixelData(this.pixels, this.width);
}
