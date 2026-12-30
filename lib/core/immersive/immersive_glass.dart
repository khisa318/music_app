// ignore_for_file: prefer_initializing_formals

import 'package:flutter/material.dart';

import 'immersive_liquid_glass.dart';
import 'immersive_tokens.dart';

/// Compatibility name for existing call sites.
///
/// This wrapper deliberately uses the third-party Liquidum [ImmersiveLiquidGlass]
/// implementation; it does not add a separate BackdropFilter-based glass layer.
class ImmersiveGlass extends StatelessWidget {
  const ImmersiveGlass({
    super.key,
    required Widget child,
    BorderRadiusGeometry borderRadius = const BorderRadius.all(
      Radius.circular(ImmersiveTokens.cardRadius),
    ),
    Color? fill,
    double? opacity,
    double? blur,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    EdgeInsetsGeometry margin = EdgeInsets.zero,
  }) : _child = child,
       _borderRadius = borderRadius,
       _fill = fill,
       _opacity = opacity,
       _blur = blur,
       _padding = padding,
       _margin = margin;

  final Widget _child;
  final BorderRadiusGeometry _borderRadius;
  final Color? _fill;
  final double? _opacity;
  final double? _blur;
  final EdgeInsetsGeometry _padding;
  final EdgeInsetsGeometry _margin;

  @override
  Widget build(BuildContext context) {
    return ImmersiveLiquidGlass(
      borderRadius: _borderRadius,
      fill: _fill,
      opacity: _opacity,
      blur: _blur,
      padding: _padding,
      margin: _margin,
      child: _child,
    );
  }
}
