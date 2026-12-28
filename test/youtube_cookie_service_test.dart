import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/providers/settings_provider.dart';
import 'package:music_app/core/services/yt_music_api.dart' as yt_music_api;
import 'package:music_app/core/services/youtube_cookie_service.dart';
import 'package:music_app/features/settings/presentation/screens/youtube_cookies_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    YouTubeCookieService.storageOverride = null;
    YouTubeCookieService.skipClientRefresh = true;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  tearDown(() {
    YouTubeCookieService.storageOverride = null;
    YouTubeCookieService.skipClientRefresh = false;
    yt_music_api.setYouTubeMusicCookie(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          null,
        );
  });

  test('normalize accepts a raw Cookie header', () {
    final result = YouTubeCookieService.normalize(
      'Cookie: VISITOR_INFO1_LIVE=abc123; SID=xyz;  ; badpair',
    );

    expect(result, 'VISITOR_INFO1_LIVE=abc123; SID=xyz');
  });

  test('normalize accepts a Netscape cookies.txt export', () {
    const netscape =
        '# Netscape HTTP Cookie File\n'
        '#HttpOnly_.youtube.com\tTRUE\t/\tTRUE\t1800000000\tSID\tabc\n'
        '.google.com\tTRUE\t/\tTRUE\t1800000000\tHSID\txyz\n'
        '.example.com\tTRUE\t/\tFALSE\t1800000000\tskip\tme\n';

    expect(YouTubeCookieService.normalize(netscape), 'SID=abc; HSID=xyz');
  });

  test('normalize accepts a JSON cookie export', () {
    const jsonExport =
        '[{"domain":".youtube.com","name":"SID","value":"abc"},'
        '{"domain":"music.youtube.com","name":"HSID","value":"xyz"},'
        '{"domain":".example.com","name":"skip","value":"me"}]';

    expect(YouTubeCookieService.normalize(jsonExport), 'SID=abc; HSID=xyz');
  });

  test('normalize ignores empty or invalid input', () {
    expect(YouTubeCookieService.normalize('   '), isNull);
    expect(YouTubeCookieService.normalize('# only comments\n'), isNull);
    expect(YouTubeCookieService.normalize('not-a-cookie'), isNull);
  });

  test('applying cookie updates YouTube Music API header', () {
    yt_music_api.setYouTubeMusicCookie('SID=abc; HSID=xyz');
    expect(yt_music_api.headers['cookie'], 'SID=abc; HSID=xyz');

    yt_music_api.setYouTubeMusicCookie(null);
    expect(yt_music_api.headers['cookie'], yt_music_api.defaultCookie);
  });

  testWidgets('cookie screen saves and clears pasted cookies', (tester) async {
    final settingsProvider = SettingsProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settingsProvider,
        child: const MaterialApp(home: YouTubeCookiesScreen()),
      ),
    );

    expect(find.text('Where to get YouTube cookies'), findsOneWidget);
    expect(find.text('No cookies set'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'VISITOR_INFO1_LIVE=abc; SID=xyz',
    );
    await tester.tap(find.text('Save cookies'));
    await tester.pumpAndSettle();

    expect(settingsProvider.youtubeCookie, 'VISITOR_INFO1_LIVE=abc; SID=xyz');
    expect(yt_music_api.headers['cookie'], 'VISITOR_INFO1_LIVE=abc; SID=xyz');
    expect(find.text('Cookies saved on this device'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(settingsProvider.youtubeCookie, isNull);
    expect(yt_music_api.headers['cookie'], yt_music_api.defaultCookie);
    expect(find.text('No cookies set'), findsOneWidget);
  });
}
