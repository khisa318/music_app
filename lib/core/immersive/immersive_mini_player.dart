import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import 'immersive_liquid_glass.dart';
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
    final reduceEffects = context.select<SettingsProvider, bool>(
      (settings) => settings.reduceEffectsEnabled,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ImmersiveTokens.gutter),
      child: Semantics(
        button: true,
        label: 'Open player',
        child: GestureDetector(
          onTap: onExpand,
          child: ImmersiveLiquidGlass(
            reduceEffects: reduceEffects,
            borderRadius: BorderRadius.circular(24),
            tint: Colors.white.withValues(alpha: 0.12),
            interactive: true,
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            child: child,
          ),
        ),
      ),
    );
  }
}
