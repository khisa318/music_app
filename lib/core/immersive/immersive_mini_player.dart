import 'package:flutter/material.dart';

import 'immersive_liquid_glass.dart';

class ImmersiveMiniPlayer extends StatelessWidget {
  const ImmersiveMiniPlayer({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ImmersiveLiquidGlass(
      borderRadius: BorderRadius.circular(24),
      interactive: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: child,
      ),
    );
  }
}
