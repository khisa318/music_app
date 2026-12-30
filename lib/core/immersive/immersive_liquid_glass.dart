import 'package:flutter/material.dart';
import 'package:liquidum/liquidum.dart';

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
    this.fill,
    this.opacity,
    this.blur,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.interactive = false,
    this.useLens = false,
  });

  final Widget child;
  final GlassStyle style;
  final BorderRadiusGeometry borderRadius;
  final Color? tint;
  final Color? fill;
  final double? opacity;
  final double? blur;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final bool interactive;
  final bool useLens;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final resolvedRadius = borderRadius.resolve(Directionality.of(context));
    final baseTint =
        tint ??
        fill ??
        ImmersiveTokens.glassFillFor(
          brightness,
        ).withValues(alpha: brightness == Brightness.dark ? 0.34 : 0.22);
    final tintColor = opacity == null
        ? baseTint
        : baseTint.withValues(alpha: opacity!.clamp(0.0, 1.0));
    final content = Glass(
      style: style,
      radius: resolvedRadius.topLeft.x,
      tint: tintColor,
      brightness: brightness,
      interactive: interactive,
      child: Padding(padding: padding, child: child),
    );

    return Padding(padding: margin, child: content);
  }
}
