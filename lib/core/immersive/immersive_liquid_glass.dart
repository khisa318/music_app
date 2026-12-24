import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:liquidum/liquidum.dart';

import 'immersive_glass.dart';
import 'immersive_tokens.dart';

class ImmersiveLiquidGlass extends StatelessWidget {
  const ImmersiveLiquidGlass({
    super.key,
    required this.child,
    this.style = GlassStyle.clear,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(ImmersiveTokens.cardRadius),
    ),
    this.tint,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.interactive = false,
    this.useLens = false,
  });

  final Widget child;
  final GlassStyle style;
  final BorderRadiusGeometry borderRadius;
  final Color? tint;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool interactive;
  final bool useLens;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final platform = Theme.of(context).platform;
    final isMobile =
        !kIsWeb &&
        (platform == TargetPlatform.android || platform == TargetPlatform.iOS);

    final resolvedRadius = borderRadius.resolve(Directionality.of(context));
    final content = isMobile && useLens
        ? Glass(
            style: style,
            radius: resolvedRadius.topLeft.x,
            tint: tint,
            brightness: Brightness.dark,
            interactive: interactive,
            child: Padding(padding: padding, child: child),
          )
        : ImmersiveGlass(
            borderRadius: borderRadius,
            fill: tint ?? ImmersiveTokens.glassFillFor(brightness),
            opacity: tint?.a,
            padding: padding,
            child: child,
          );

    return Padding(padding: margin, child: content);
  }
}
