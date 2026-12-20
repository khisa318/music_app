import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/immersive/immersive_app_backdrop.dart';
import 'package:music_app/core/immersive/immersive_tokens.dart';

void main() {
  testWidgets('uses a tinted dark backdrop and animates artwork changes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ImmersiveAppBackdrop(
          tint: Color(0xFFFF4F7B),
          reduceEffects: false,
        ),
      ),
    );

    final background = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    final decoration = background.decoration! as BoxDecoration;

    expect(background.duration, ImmersiveTokens.tintDuration);
    expect(decoration.color, ImmersiveTokens.page);
    expect(decoration.gradient, isA<RadialGradient>());
  });

  testWidgets('snaps tint changes when effects are reduced', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ImmersiveAppBackdrop(
          tint: Color(0xFFFF4F7B),
          reduceEffects: true,
        ),
      ),
    );

    final background = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );

    expect(background.duration, Duration.zero);
  });
}
