import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquidum/liquidum.dart';
import 'package:music_app/core/immersive/immersive_components.dart';
import 'package:music_app/core/immersive/immersive_glass.dart';
import 'package:music_app/core/immersive/immersive_liquid_glass.dart';
import 'package:music_app/core/providers/settings_provider.dart';
import 'package:music_app/core/theme/app_theme.dart';
import 'package:music_app/core/widgets/glass_modal.dart';
import 'package:music_app/core/widgets/liquid_glass.dart';
import 'package:music_app/features/onboarding/presentation/screens/intro_screen.dart';
import 'package:music_app/features/search/presentation/widgets/immersive_search_widgets.dart';
import 'package:provider/provider.dart';

Widget _wrap(Widget child, {TargetPlatform platform = TargetPlatform.android}) {
  return ChangeNotifierProvider(
    create: (_) => SettingsProvider(),
    child: MaterialApp(
      home: Theme(
        data: AppTheme.immersiveDarkTheme(
          const Color(0xFFFF4F7B),
        ).copyWith(platform: platform),
        child: Scaffold(body: child),
      ),
    ),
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
          podcastsLabel: 'Podcasts',
          profileLabel: 'Profile',
          searchLabel: 'Search',
        ),
      ),
    );

    expect(find.text('Home'), findsWidgets);
    expect(find.text('Library'), findsWidgets);
    expect(find.text('Podcasts'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);

    await tester.tap(find.text('Profile').first, warnIfMissed: false);
    expect(selected, 3);
    await tester.tap(find.byIcon(Icons.search_rounded), warnIfMissed: false);
    expect(selected, 4);
  });

  testWidgets('mobile onboarding uses a black Liquid Glass layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(const IntroScreen()));

    expect(find.text('Your sound, in one place'), findsOneWidget);
    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
    expect(
      tester
          .widgetList<Scaffold>(find.byType(Scaffold))
          .any((scaffold) => scaffold.backgroundColor == Colors.black),
      isTrue,
    );
  });

  testWidgets('immersive search field uses Liquidum for its input and mode', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      _wrap(
        ImmersiveSearchField(
          controller: controller,
          focusNode: focusNode,
          hint: 'Songs, artists, albums...',
          onChanged: (_) {},
          onSubmitted: (_) {},
          onClear: () {},
          onVoice: () {},
          modeLabels: const ['YouTube Music', 'YouTube'],
          selectedMode: 0,
          onModeChanged: (_) {},
        ),
      ),
    );

    expect(find.text('Songs, artists, albums...'), findsOneWidget);
    expect(find.byType(Glass), findsNWidgets(2));
  });

  testWidgets('mobile Material buttons use Liquidum glass surfaces', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Theme(
          data: AppTheme.immersiveMobileTheme(
            const Color(0xFFFF4F7B),
            reduceEffects: false,
          ),
          child: FilledButton(onPressed: () {}, child: const Text('Continue')),
        ),
      ),
    );

    expect(find.byType(Glass), findsOneWidget);
  });

  testWidgets('mobile Material buttons honor reduced effects', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Theme(
          data: AppTheme.immersiveMobileTheme(
            const Color(0xFFFF4F7B),
            reduceEffects: true,
          ),
          child: FilledButton(onPressed: () {}, child: const Text('Continue')),
        ),
      ),
    );

    expect(find.byType(Glass), findsNothing);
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

  testWidgets(
    'Liquid Glass adapter uses the plain-glass reduced-effects path',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const ImmersiveLiquidGlass(
            reduceEffects: true,
            child: Text('Reduced effects'),
          ),
        ),
      );

      expect(find.byType(ImmersiveGlass), findsOneWidget);
      expect(find.byType(Glass), findsNothing);
    },
  );

  testWidgets('Liquid Glass adapter uses Liquidum on mobile', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveLiquidGlass(
          reduceEffects: false,
          child: Text('Liquid Glass'),
        ),
      ),
    );

    expect(find.byType(Glass), findsOneWidget);
    expect(find.byType(ImmersiveGlass), findsNothing);
  });

  testWidgets('Liquid Glass adapter preserves the desktop glass path', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveLiquidGlass(
          reduceEffects: false,
          child: Text('Desktop glass'),
        ),
        platform: TargetPlatform.linux,
      ),
    );

    expect(find.byType(ImmersiveGlass), findsOneWidget);
    expect(find.byType(Glass), findsNothing);
  });

  testWidgets('Shared sheets use Liquidum only on narrow mobile layouts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(const GlassSheet(child: Text('Mobile sheet'))),
    );
    expect(find.byType(Glass), findsOneWidget);
    expect(find.byType(LiquidGlass), findsNothing);

    await tester.pumpWidget(
      _wrap(
        const GlassSheet(child: Text('Desktop sheet')),
        platform: TargetPlatform.linux,
      ),
    );
    final sheetContext = tester.element(find.byType(GlassSheet));
    expect(Theme.of(sheetContext).platform, TargetPlatform.linux);
    expect(MediaQuery.sizeOf(sheetContext).width, 400);
    expect(find.byType(LiquidGlass), findsOneWidget);
    expect(find.byType(Glass), findsNothing);
  });

  testWidgets('modal bottom sheets get one Liquidum surface on mobile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () {
              showImmersiveModalBottomSheet<void>(
                context: context,
                builder: (_) => const GlassSheet(child: Text('Sheet content')),
              );
            },
            child: const Text('Open sheet'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Sheet content'), findsOneWidget);
    expect(find.byType(Glass), findsOneWidget);
  });

  testWidgets('mobile glass confirmations return the selected action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    bool? result;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showGlassConfirmation(
                context: context,
                title: 'Delete item?',
                message: 'This cannot be undone.',
                cancelLabel: 'Cancel',
                confirmLabel: 'Delete',
                destructive: true,
              );
            },
            child: const Text('Open confirmation'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(result, isTrue);

    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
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
                podcastsLabel: 'Podcasts',
                profileLabel: 'Profile',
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

    await tester.tap(find.text('Library').first, warnIfMissed: false);
    expect(selected, 1);
  });

  testWidgets('Immersive bottom clearance reserves dock space', (tester) async {
    await tester.pumpWidget(_wrap(const ImmersiveBottomClearance()));

    expect(tester.getSize(find.byType(SizedBox)).height, 170);
  });
}
