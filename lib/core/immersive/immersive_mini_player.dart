import 'package:flutter/material.dart';

import 'immersive_glass.dart';
import 'immersive_tokens.dart';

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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ImmersiveTokens.gutter),
      child: Semantics(
        button: true,
        label: 'Open player',
        child: GestureDetector(
          onTap: onExpand,
          child: ImmersiveGlass(
            borderRadius: BorderRadius.circular(24),
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: child,
          ),
        ),
      ),
    );
  }
}
