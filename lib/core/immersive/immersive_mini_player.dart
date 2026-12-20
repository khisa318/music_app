import 'package:flutter/material.dart';

import 'immersive_liquid_glass.dart';

class ImmersiveMiniPlayer extends StatelessWidget {
  const ImmersiveMiniPlayer({
    super.key,
    required this.child,
    required this.onExpand,
  });

  final Widget child;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open player',
      child: GestureDetector(
        onTap: onExpand,
        child: ImmersiveLiquidGlass(
          borderRadius: BorderRadius.circular(24),
          interactive: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: child,
          ),
        ),
      ),
    );
  }
}
