import 'package:flutter/material.dart';

import '../../../player/presentation/screens/immersive_full_player_screen.dart';

class FullPlayerScreen extends StatelessWidget {
  const FullPlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ImmersiveFullPlayerScreen(
      onMinimize: () => Navigator.of(context).maybePop(),
    );
  }
}
