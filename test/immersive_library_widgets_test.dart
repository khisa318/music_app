import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/theme/app_theme.dart';
import 'package:music_app/features/library/presentation/widgets/immersive_library_widgets.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.immersiveDarkTheme(const Color(0xFFFF4F7B)),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('Immersive library chip row reports selection', (tester) async {
    var selected = -1;

    await tester.pumpWidget(
      _wrap(
        ImmersiveLibraryChipRow(
          labels: const ['All songs', 'Playlists'],
          selectedIndex: 0,
          onSelected: (index) => selected = index,
        ),
      ),
    );

    await tester.tap(find.text('Playlists'));
    expect(selected, 1);
  });

  testWidgets('Immersive library header action reports taps', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      _wrap(
        ImmersiveLibraryHeaderAction(
          icon: Icons.person_rounded,
          label: 'Profile',
          onTap: () => tapped = true,
        ),
      ),
    );

    await tester.tap(find.text('Profile'));
    expect(tapped, isTrue);
  });
}
