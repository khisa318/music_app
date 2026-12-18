import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../immersive/immersive_tokens.dart';

class ImmersiveGlass extends StatelessWidget {
  const ImmersiveGlass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(ImmersiveTokens.cardRadius),
    ),
    this.fill,
    this.opacity,
    this.blur = 22,
    this.saturation = 1.45,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.boxShadow,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final Color? fill;
  final double? opacity;
  final double blur;
  final double saturation;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final List<BoxShadow>? boxShadow;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final reduced = _reduceEffectsEnabled(context);

    final base = fill ?? ImmersiveTokens.glassFillFor(brightness);
    final alpha = opacity ?? (brightness == Brightness.dark ? 0.88 : 0.72);

    final filter = reduced
        ? null
        : ImageFilter.compose(
            outer: ColorFilter.matrix(_saturationMatrix(saturation)),
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          );

    final glass = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            base.withValues(alpha: (alpha * 1.08).clamp(0, 1)),
            base.withValues(alpha: alpha),
            base.withValues(alpha: (alpha * 0.86).clamp(0, 1)),
          ],
        ),
      ),
      child: Padding(padding: padding, child: child),
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow:
            boxShadow ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.34),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          children: [
            if (filter != null) BackdropFilter(filter: filter, child: glass),
            if (filter == null) glass,
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    border: Border.all(
                      color: ImmersiveTokens.glassEdge,
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _reduceEffectsEnabled(BuildContext context) {
    try {
      return Provider.of<SettingsProvider>(context).reduceEffectsEnabled;
    } catch (_) {
      return false;
    }
  }
}

List<double> _saturationMatrix(double saturation) {
  const r = 0.2126;
  const g = 0.7152;
  const b = 0.0722;
  final i = 1 - saturation;

  return <double>[
    i * r + saturation,
    i * g,
    i * b,
    0,
    0,
    i * r,
    i * g + saturation,
    i * b,
    0,
    0,
    i * r,
    i * g,
    i * b + saturation,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}
