import 'package:flutter/material.dart';

class ImmersiveAppBackdrop extends StatelessWidget {
  const ImmersiveAppBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      key: ValueKey('solid-app-background'),
      color: Colors.black,
    );
  }
}
