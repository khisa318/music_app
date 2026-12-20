import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:liquidum/liquidum.dart';

import 'immersive_glass.dart';
import 'immersive_tokens.dart';

class ImmersiveLiquidGlass extends StatelessWidget {
  const ImmersiveLiquidGlass({
    super.key,
    required this.child,
    required this.reduceEffects,
    this.style = GlassStyle.clear,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(ImmersiveTokens.cardRadius),
    ),
    this.tint,
    this.reducedFill,
    this.reducedOpacity,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.interactive = false,
  });

  final Widget child;
  final bool reduceEffects;
  final GlassStyle style;
  final BorderRadius borderRadius;
  final Color? tint;
  final Color? reducedFill;
  final double? reducedOpacity;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final isMobile =
        !kIsWeb &&
        (platform == TargetPlatform.android || platform == TargetPlatform.iOS);

    final content = !isMobile
        ? ImmersiveGlass(
            borderRadius: borderRadius,
            padding: padding,
            child: child,
          )
        : reduceEffects
        ? ImmersiveGlass(
            borderRadius: borderRadius,
            fill: reducedFill ?? ImmersiveTokens.glassFill,
            opacity: reducedOpacity ?? 0.72,
            blur: 0,
            padding: padding,
            child: child,
          )
        : Glass(
            style: style,
            radius: borderRadius.topLeft.x,
            tint: tint,
            brightness: Brightness.dark,
            interactive: interactive,
            child: Padding(padding: padding, child: child),
          );

    return Padding(padding: margin, child: content);
  }
}
