import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/immersive/immersive_app_backdrop.dart';

void main() {
  testWidgets('uses an untinted pure-black backdrop', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ImmersiveAppBackdrop()));

    final background = tester.widget<ColoredBox>(
      find.byKey(const ValueKey('solid-app-background')),
    );
    expect(background.color, Colors.black);
  });
}
