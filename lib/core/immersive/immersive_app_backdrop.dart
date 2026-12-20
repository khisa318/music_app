import 'package:flutter/material.dart';

import 'immersive_tokens.dart';

class ImmersiveAppBackdrop extends StatelessWidget {
  const ImmersiveAppBackdrop({
    super.key,
    required this.tint,
    required this.reduceEffects,
  });

  final Color tint;
  final bool reduceEffects;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedContainer(
          duration: reduceEffects
              ? ImmersiveTokens.reducedMotionDuration
              : ImmersiveTokens.tintDuration,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: ImmersiveTokens.page,
            gradient: RadialGradient(
              center: const Alignment(0, -0.75),
              radius: 1.25,
              colors: [
                tint.withValues(alpha: 0.18),
                tint.withValues(alpha: 0.05),
                Colors.transparent,
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
