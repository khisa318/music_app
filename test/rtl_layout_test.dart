import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/constants/app_locales.dart';
import 'package:music_app/core/immersive/immersive_components.dart';
import 'package:music_app/core/immersive/immersive_tokens.dart';
import 'package:music_app/core/theme/app_theme.dart';
import 'package:music_app/core/utils/rtl_utils.dart';
import 'package:music_app/core/utils/system_rtl.dart';
import 'package:music_app/core/widgets/glass_modal.dart';
import 'package:music_app/features/settings/presentation/widgets/settings_surface.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app({required Widget child, Locale locale = const Locale('ar')}) {
  return EasyLocalization(
    supportedLocales: AppLocales.supported,
    path: 'assets/translations',
    fallbackLocale: const Locale('en'),
    startLocale: locale,
    saveLocale: false,
    assetLoader: const RootBundleAssetLoader(),
    child: Builder(
      builder: (context) => MaterialApp(
        locale: context.locale,
        localizationsDelegates: context.localizationDelegates,
        supportedLocales: context.supportedLocales,
        theme: AppTheme.immersiveDarkTheme(const Color(0xFFFF4F7B)),
        home: Scaffold(body: child),
      ),
    ),
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(_app(child: child, locale: locale));
  await tester.pumpAndSettle();
}

Future<void> _switchLocale(WidgetTester tester, Locale locale) async {
  await EasyLocalization.of(
    tester.element(find.byType(MaterialApp)),
  )!.setLocale(locale);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues({}));
  setUp(rootBundle.clear);

  testWidgets('Arabic and Urdu locales turn on RTL directionality', (
    tester,
  ) async {
    expect(AppLocales.codes, containsAll(['ar', 'ur']));

    await _pumpApp(tester, const Text('label'), locale: const Locale('en'));
    expect(
      Directionality.of(tester.element(find.text('label'))),
      ui.TextDirection.ltr,
    );

    for (final locale in const [Locale('ar'), Locale('ur'), Locale('en')]) {
      await _switchLocale(tester, locale);
      expect(
        Directionality.of(tester.element(find.text('label'))),
        locale.languageCode == 'en'
            ? ui.TextDirection.ltr
            : ui.TextDirection.rtl,
      );
    }
  });

  testWidgets('navigation icon helpers mirror between LTR and RTL', (
    tester,
  ) async {
    late bool rtl;
    late IconData back;
    late IconData simpleBack;
    late IconData forward;
    late IconData chevron;

    Widget probe() => Builder(
      builder: (context) {
        rtl = isRtl(context);
        back = backArrowIcon(context);
        simpleBack = simpleBackArrowIcon(context);
        forward = forwardArrowIcon(context);
        chevron = forwardChevronIcon(context);
        return const SizedBox.shrink();
      },
    );

    await _pumpApp(tester, probe());
    expect(rtl, isTrue);
    expect(back, Icons.arrow_forward_ios_rounded);
    expect(simpleBack, Icons.arrow_forward);
    expect(forward, Icons.arrow_back_rounded);
    expect(chevron, Icons.chevron_left_rounded);

    await _switchLocale(tester, const Locale('en'));
    expect(rtl, isFalse);
    expect(back, Icons.arrow_back_ios_new_rounded);
    expect(simpleBack, Icons.arrow_back);
    expect(forward, Icons.arrow_forward_rounded);
    expect(chevron, Icons.chevron_right_rounded);
  });

  testWidgets('immersive top bar aligns its title to the RTL start', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      ImmersiveTopBar(title: 'مرحبا', leading: const Icon(Icons.menu)),
    );

    expect(
      tester.getRect(find.byIcon(Icons.menu)).left,
      greaterThan(tester.getRect(find.text('مرحبا')).left),
    );
    expect(
      tester
          .widget<AnimatedSize>(find.byType(AnimatedSize))
          .alignment
          .resolve(ui.TextDirection.rtl),
      Alignment.centerRight,
    );
  });

  testWidgets('immersive back button points toward the RTL start', (
    tester,
  ) async {
    await _pumpApp(tester, const ImmersiveBackButton());
    expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsOneWidget);

    await _switchLocale(tester, const Locale('en'));
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
  });

  testWidgets(
    'immersive tab bar puts Home at the RTL start and Search at the end',
    (tester) async {
      var selected = 0;
      await _pumpApp(
        tester,
        ImmersiveTabBar(
          index: selected,
          onChanged: (value) => selected = value,
          homeLabel: 'Home',
          libraryLabel: 'Library',
          podcastsLabel: 'Podcasts',
          profileLabel: 'Profile',
          searchLabel: 'Search',
        ),
      );

      final home = tester.getCenter(find.text('Home').first);
      final profile = tester.getCenter(find.text('Profile').first);
      final search = tester.getCenter(find.byIcon(Icons.search_rounded));
      expect(home.dx, greaterThan(profile.dx));
      expect(profile.dx, greaterThan(search.dx));

      await tester.tapAt(profile);
      expect(selected, 3);
      await tester.tap(find.byIcon(Icons.search_rounded));
      expect(selected, 4);
    },
  );

  testWidgets('bottom chrome gutter insets resolve from the RTL start', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      ImmersiveBottomChrome(
        index: 0,
        onChanged: (_) {},
        homeLabel: 'Home',
        libraryLabel: 'Library',
        podcastsLabel: 'Podcasts',
        profileLabel: 'Profile',
        searchLabel: 'Search',
      ),
    );

    final directional = tester
        .widgetList<Padding>(find.byType(Padding))
        .firstWhere((padding) => padding.padding is EdgeInsetsDirectional);
    expect(
      directional.padding.resolve(ui.TextDirection.rtl).right,
      ImmersiveTokens.gutter,
    );
  });

  testWidgets('glass sheets and settings chevrons follow RTL', (tester) async {
    await _pumpApp(
      tester,
      GlassSheet(
        borderRadius: const BorderRadiusDirectional.only(
          topStart: Radius.circular(24),
          topEnd: Radius.circular(8),
        ),
        child: const SettingsChevron(
          isDarkMode: true,
          accentColor: Colors.white,
        ),
      ),
    );

    final sheet = tester.widget<GlassSheet>(find.byType(GlassSheet));
    final resolved = sheet.borderRadius.resolve(ui.TextDirection.rtl);
    expect(resolved.topRight, const Radius.circular(24));
    expect(resolved.topLeft, const Radius.circular(8));
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
  });

  testWidgets('Android forced RTL is read from the platform channel', (
    tester,
  ) async {
    final previous = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previous);

    var forced = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.khisa318.musiX/layout_direction'),
          (call) async => call.method == 'isRtlForced' ? forced : null,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.khisa318.musiX/layout_direction'),
            null,
          ),
    );

    expect(await isSystemRtlForced(), isTrue);
    forced = false;
    expect(await isSystemRtlForced(), isFalse);
    debugDefaultTargetPlatformOverride = previous;
  });
}
