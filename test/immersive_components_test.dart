import 'package:flutter/cupertino.dart';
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
import 'package:music_app/core/widgets/liquid_glass.dart';
import 'package:music_app/features/home/presentation/widgets/immersive_home_widgets.dart';
import 'package:music_app/features/library/presentation/widgets/immersive_library_widgets.dart';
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
    expect(find.bySemanticsLabel('Search'), findsOneWidget);
    final barGlass = tester.widget<Glass>(
      find.ancestor(of: find.text('Home').first, matching: find.byType(Glass)),
    );
    expect(barGlass.style, GlassStyle.clear);
    expect(barGlass.tint, isNotNull);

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

  testWidgets('search input and mode controls do not blur scroll content', (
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
    expect(find.byType(Glass), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('mobile buttons use static surfaces without backdrop glass', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Theme(
          data: AppTheme.immersiveMobileTheme(const Color(0xFFFF4F7B)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(onPressed: () {}, child: const Text('Continue')),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.notifications_none_rounded),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(Glass), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Immersive top bar shows title and profile disc', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ImmersiveTopBar(
          title: 'Good evening',
          subtitle: 'Pick up where you left off',
          leading: const Icon(Icons.album, key: ValueKey('brand-icon')),
          titleStyle: const TextStyle(fontSize: 20),
          onProfileTap: () {},
        ),
      ),
    );

    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('Pick up where you left off'), findsOneWidget);
    expect(find.byKey(const ValueKey('brand-icon')), findsOneWidget);
    expect(tester.widget<Text>(find.text('Good evening')).style?.fontSize, 20);
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);
  });

  testWidgets('collapsed home top bar has no moving backdrop blur', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveTopBar(
          title: 'Good afternoon',
          collapsed: true,
          leading: Icon(Icons.album),
        ),
      ),
    );

    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Liquid Glass adapter uses frosted glass on mobile by default', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const ImmersiveLiquidGlass(child: Text('Liquid Glass'))),
    );

    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
    expect(find.byType(Glass), findsOneWidget);
  });

  testWidgets('Liquid Glass adapter keeps the lens when requested on mobile', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveLiquidGlass(useLens: true, child: Text('Sliding lens')),
      ),
    );

    expect(find.byType(Glass), findsOneWidget);
    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
    final glass = tester.widget<Glass>(find.byType(Glass));
    expect(glass.style, GlassStyle.clear);
    expect(glass.tint, isNotNull);
  });

  testWidgets('Liquid Glass adapter preserves the desktop glass path', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveLiquidGlass(child: Text('Desktop glass')),
        platform: TargetPlatform.linux,
      ),
    );

    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
    expect(find.byType(Glass), findsOneWidget);
  });

  testWidgets('Shared sheets avoid lens refraction on mobile and desktop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(const GlassSheet(child: Text('Mobile sheet'))),
    );
    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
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
    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
    expect(find.byType(Glass), findsOneWidget);
  });

  testWidgets('modal bottom sheets get one frosted surface on mobile', (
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
    expect(find.byType(ImmersiveLiquidGlass), findsOneWidget);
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

  testWidgets('mobile glass text prompts return entered text', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = TextEditingController(text: 'Old name');
    addTearDown(controller.dispose);
    String? result;

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showGlassTextInput(
                context: context,
                title: 'Rename item',
                controller: controller,
                placeholder: 'Name',
                cancelLabel: 'Cancel',
                confirmLabel: 'Save',
              );
            },
            child: const Text('Open input'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open input'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), '  New name  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(result, 'New name');
  });

  testWidgets('scrollable home, library, and search chips avoid custom blur', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            ImmersiveHomeFacets(
              selected: ImmersiveHomeFacet.all,
              labels: const {
                ImmersiveHomeFacet.all: 'All',
                ImmersiveHomeFacet.music: 'Music',
                ImmersiveHomeFacet.podcasts: 'Podcasts',
                ImmersiveHomeFacet.audiobooks: 'Audiobooks',
              },
              onChanged: (_) {},
            ),
            ImmersiveLibraryChipRow(
              labels: const ['All', 'Playlists'],
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            ImmersiveSearchChipRow(
              labels: const ['Songs', 'Artists'],
              onSelected: (_) {},
            ),
          ],
        ),
      ),
    );

    expect(find.byType(ImmersiveLiquidGlass), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Immersive bottom chrome hosts mini player and tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var selected = 0;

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
                onExpandPlayer: () {},
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.text('Now playing'), findsOneWidget);
    final miniPlayerBounds = tester.getRect(
      find.ancestor(
        of: find.text('Now playing'),
        matching: find.byType(ImmersiveLiquidGlass),
      ),
    );
    expect(miniPlayerBounds.left, 20);
    expect(miniPlayerBounds.width, 360);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Now playing'),
        matching: find.byType(ImmersiveLiquidGlass),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.byIcon(Icons.search_rounded),
        matching: find.byType(ImmersiveLiquidGlass),
      ),
      findsOneWidget,
    );
    final tabGlass = tester.widget<Glass>(
      find.ancestor(of: find.byType(GlassTabBar), matching: find.byType(Glass)),
    );
    expect(tabGlass.style, GlassStyle.clear);
    expect(tabGlass.tint, isNotNull);
    expect(find.byType(GlassTabBar), findsOneWidget);

    await tester.tap(find.text('Library').first, warnIfMissed: false);
    expect(selected, 1);
  });

  testWidgets('Immersive bottom clearance reserves dock space', (tester) async {
    await tester.pumpWidget(_wrap(const ImmersiveBottomClearance()));

    expect(tester.getSize(find.byType(SizedBox)).height, 170);
  });
}
