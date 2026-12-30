import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquidum/liquidum.dart';
import 'package:music_app/core/immersive/immersive_glass.dart';
import 'package:music_app/core/immersive/immersive_liquid_glass.dart';
import 'package:music_app/shared/components/app_snackbar.dart';

void main() {
  Future<void> showInfoSnackbar(
    WidgetTester tester, {
    required double width,
    required TargetPlatform platform,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: platform),
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 800)),
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => AppSnackBar.showInfo(context, 'Notice'),
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets('uses glass for mobile snackbars', (tester) async {
    await showInfoSnackbar(
      tester,
      width: 390,
      platform: TargetPlatform.android,
    );

    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
    expect(find.byType(Glass), findsOneWidget);
  });

  testWidgets('leaves desktop snackbars unchanged', (tester) async {
    await showInfoSnackbar(
      tester,
      width: 1000,
      platform: TargetPlatform.windows,
    );

    expect(find.byType(ImmersiveLiquidGlass), findsNothing);
  });
}
