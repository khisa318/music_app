import 'package:flutter/material.dart';
import 'package:liquidum/liquidum.dart';

import '../immersive/immersive_liquid_glass.dart';

/// A frosted "liquid glass" surface: the backdrop is blurred and slightly
/// saturated, then covered with a faint tint and framed with a soft specular
/// rim, so it reads as a sheet of glass rather than a flat panel.
///
/// Whatever is painted behind the widget - scrolling content, the animated app
/// background - is still visible, just softened, so movement reads through the
/// glass. Keep the child itself transparent so the tint is the only surface
/// treatment.
///
/// Used for the floating bottom dock, the player chrome and the glass bars.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.blur = 16,
    this.tint = Colors.white,
    this.opacity = 0.10,
    this.highlight,
    this.borderWidth = 1.0,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.boxShadow,
    this.saturation = 1.3,
  });

  final Widget child;

  /// Corner rounding of the glass sheet.
  final BorderRadiusGeometry borderRadius;

  /// Backdrop blur amount, in logical pixels. Zero disables the blur.
  final double blur;

  /// Base tint laid over the blurred backdrop.
  final Color tint;

  /// Alpha of [tint]. Kept low so the backdrop stays fully legible.
  final double opacity;

  /// Backdrop saturation. Values above 1 make the colours behind the glass
  /// "pop" the way liquid glass does; 1.0 disables the effect.
  final double saturation;

  /// Colour of the specular rim. Defaults to a theme-aware translucent white.
  final Color? highlight;

  final double borderWidth;

  final EdgeInsetsGeometry padding;

  final EdgeInsetsGeometry margin;

  final List<BoxShadow>? boxShadow;

  @override
  Widget build(BuildContext context) {
    return ImmersiveLiquidGlass(
      style: GlassStyle.regular,
      borderRadius: borderRadius,
      tint: tint.withValues(alpha: opacity.clamp(0.0, 1.0)),
      padding: padding,
      margin: margin,
      child: child,
    );
  }
}
