import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/immersive/immersive_components.dart';
import 'package:music_app/core/theme/app_theme.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.immersiveDarkTheme(const Color(0xFFFF4F7B)),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('Immersive tab bar highlights Home by default', (tester) async {
    var selected = 0;

    await tester.pumpWidget(
      _wrap(
        ImmersiveTabBar(
          index: selected,
          onChanged: (value) => selected = value,
          homeLabel: 'Home',
          libraryLabel: 'Library',
          searchLabel: 'Search',
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.search_rounded));
    expect(selected, 2);
  });

  testWidgets('Immersive top bar shows title and profile disc', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ImmersiveTopBar(
          title: 'Good evening',
          subtitle: 'Pick up where you left off',
          onProfileTap: () {},
        ),
      ),
    );

    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('Pick up where you left off'), findsOneWidget);
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);
  });

  testWidgets('Immersive bottom chrome hosts mini player and tabs', (
    tester,
  ) async {
    var selected = 0;
    var expanded = false;

    await tester.pumpWidget(
      _wrap(
        Stack(
          children: [
            const Positioned.fill(child: SizedBox.expand()),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ImmersiveBottomChrome(
                index: selected,
                onChanged: (value) => selected = value,
                homeLabel: 'Home',
                libraryLabel: 'Library',
                searchLabel: 'Search',
                miniPlayer: const Center(child: Text('Now playing')),
                onExpandPlayer: () => expanded = true,
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.text('Now playing'), findsOneWidget);
    await tester.tap(
      find.ancestor(
        of: find.text('Now playing'),
        matching: find.byType(GestureDetector),
      ),
    );
    expect(expanded, isTrue);

    await tester.tap(find.text('Library'));
    expect(selected, 1);
  });

  testWidgets('Immersive bottom clearance reserves dock space', (tester) async {
    await tester.pumpWidget(_wrap(const ImmersiveBottomClearance()));

    expect(tester.getSize(find.byType(SizedBox)).height, 170);
  });
}
