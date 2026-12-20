import 'package:flutter/material.dart';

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
          child: Material(
            color: ImmersiveTokens.raisedSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: ImmersiveTokens.glassEdge),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
