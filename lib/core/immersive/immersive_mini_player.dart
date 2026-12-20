import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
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
    final reduceEffects =
        Provider.of<SettingsProvider?>(
          context,
          listen: false,
        )?.reduceEffectsEnabled ??
        false;

    return Semantics(
      button: true,
      label: 'Open player',
      child: GestureDetector(
        onTap: onExpand,
        child: ImmersiveLiquidGlass(
          reduceEffects: reduceEffects,
          borderRadius: BorderRadius.circular(24),
          reducedFill: Colors.white,
          reducedOpacity: 0.08,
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
