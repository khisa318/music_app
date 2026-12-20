import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/theme/app_theme.dart';
import 'package:music_app/core/widgets/category_grid_tile.dart';
import 'package:music_app/features/search/presentation/widgets/immersive_search_widgets.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.immersiveDarkTheme(const Color(0xFFFF4F7B)),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('category grid tile displays and selects its category', (
    tester,
  ) async {
    var selected = false;

    await tester.pumpWidget(
      _wrap(
        CategoryGridTile(
          title: 'Pop',
          icon: Icons.star_rounded,
          onTap: () => selected = true,
        ),
      ),
    );

    expect(find.text('Pop'), findsOneWidget);
    await tester.tap(find.text('Pop'));
    expect(selected, isTrue);
  });

  testWidgets('Immersive search chip row reports selection', (tester) async {
    var selected = -1;

    await tester.pumpWidget(
      _wrap(
        ImmersiveSearchChipRow(
          labels: const ['Recent', 'Pop'],
          onSelected: (index) => selected = index,
        ),
      ),
    );

    expect(find.text('Recent'), findsOneWidget);
    await tester.tap(find.text('Pop'));
    expect(selected, 1);
  });

  testWidgets('recent search chip exposes an accessible remove action', (
    tester,
  ) async {
    var removed = -1;

    await tester.pumpWidget(
      _wrap(
        ImmersiveSearchChipRow(
          labels: const ['Recent'],
          onSelected: (_) {},
          onRemoved: (index) => removed = index,
          removeTooltip: 'Remove recent search',
        ),
      ),
    );

    expect(find.byTooltip('Remove recent search'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove recent search'));
    expect(removed, 0);
  });

  testWidgets('search empty state shows query and clears search', (
    tester,
  ) async {
    var cleared = false;

    await tester.pumpWidget(
      _wrap(
        ImmersiveSearchEmptyState(
          query: 'unknown track',
          title: 'No results found',
          description: 'Try another search or browse genres.',
          clearLabel: 'Clear search',
          onClear: () => cleared = true,
        ),
      ),
    );

    expect(find.text('No results found'), findsOneWidget);
    expect(find.text('unknown track'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    expect(cleared, isTrue);
  });

  testWidgets('Immersive search field shows mode chips and actions', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'hello');
    var cleared = false;
    var voice = false;
    var mode = -1;

    await tester.pumpWidget(
      _wrap(
        ImmersiveSearchField(
          controller: controller,
          focusNode: FocusNode(),
          hint: 'Search',
          onChanged: (_) {},
          onSubmitted: (_) {},
          onClear: () => cleared = true,
          onVoice: () => voice = true,
          modeLabels: const ['YouTube Music', 'YouTube'],
          selectedMode: 0,
          onModeChanged: (index) => mode = index,
        ),
      ),
    );

    expect(find.text('YouTube Music'), findsOneWidget);
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(cleared, isTrue);

    await tester.tap(find.byIcon(Icons.mic_rounded));
    expect(voice, isTrue);

    await tester.tap(find.text('YouTube'));
    expect(mode, 1);
  });
}
