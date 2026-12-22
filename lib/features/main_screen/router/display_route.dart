import 'package:flutter/material.dart';

import '../presentation/screens/immersive_mobile_screen.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ImmersiveMobileMainScreen(key: ValueKey('MobileMainScreen'));
  }
}
