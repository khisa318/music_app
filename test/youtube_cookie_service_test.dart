import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_app/core/providers/settings_provider.dart';
import 'package:music_app/core/services/yt_music_api.dart' as yt_music_api;
import 'package:music_app/core/services/youtube_cookie_service.dart';
import 'package:music_app/core/services/youtube_innertube_api.dart';
import 'package:music_app/core/services/youtube_sync_service.dart';
import 'package:music_app/features/settings/presentation/screens/youtube_cookies_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('musix-cookies-');
    Hive.init(directory.path);
    await Hive.openBox<dynamic>('app_settings');
    YouTubeCookieService.storageOverride = null;
    YouTubeCookieService.skipClientRefresh = true;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  tearDown(() async {
    YouTubeSyncService.instanceOverride = null;
    YouTubeCookieService.storageOverride = null;
    YouTubeCookieService.skipClientRefresh = false;
    yt_music_api.setYouTubeMusicCookie(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          null,
        );
    await Hive.close();
    await directory.delete(recursive: true);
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

  test('signing secret only matches exact Google API SID cookie names', () {
    expect(
      YouTubeCookieService.signingSecret('SAPISID=one; __Secure-3PAPISID=two'),
      'one',
    );
    expect(
      YouTubeCookieService.signingSecret('MY_SAPISID=fake; SID=xyz'),
      isNull,
    );
    expect(
      YouTubeCookieService.signingSecret('__Secure-1PAPISID=three'),
      'three',
    );
    expect(YouTubeCookieService.hasApiSid('SID=xyz'), isFalse);
  });

  test('sapisidHash signs timestamp, exact secret and music origin', () {
    const cookie = 'SID=abc; __Secure-3PAPISID=my-secret';
    const timestamp = 1700000000;
    final expectedDigest = sha1.convert(
      utf8.encode('$timestamp my-secret https://music.youtube.com'),
    );

    expect(
      YouTubeCookieService.sapisidHash(cookie, timestampSeconds: timestamp),
      'SAPISIDHASH ${timestamp}_$expectedDigest',
    );
    expect(
      () => YouTubeCookieService.sapisidHash('SID=abc'),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'signedHeaders includes session identity and recomputed authorization',
    () {
      const cookie = 'SID=abc; SAPISID=secret; SESSION_INDEX=2';
      final first = YouTubeCookieService.signedHeaders(
        cookie,
        pageId: 'page-1',
        visitorData: 'visitor-1',
        clientVersion: '1.2.3',
      );
      final second = YouTubeCookieService.signedHeaders(
        cookie,
        pageId: 'page-1',
        visitorData: 'visitor-1',
        clientVersion: '1.2.3',
      );

      expect(first['x-goog-authuser'], '2');
      expect(first['x-goog-pageid'], 'page-1');
      expect(first['x-goog-visitor-id'], 'visitor-1');
      expect(first['x-youtube-client-version'], '1.2.3');
      expect(first['x-youtube-client-name'], '67');
      expect(first['authorization'], startsWith('SAPISIDHASH '));
      expect(first['authorization'], isA<String>());
      expect(second['authorization'], isA<String>());
    },
  );

  test('applySession updates YouTube Music headers with signing identity', () {
    const info = YouTubeSessionInfo(
      cookie: 'SID=abc; SAPISID=secret; SESSION_INDEX=1',
      authUser: '1',
      pageId: 'page-9',
      visitorData: 'visitor-9',
      clientVersion: '9.9.9',
    );
    YouTubeCookieService.applySession(info);

    expect(yt_music_api.headers['cookie'], info.cookie);
    expect(yt_music_api.headers['x-goog-authuser'], '1');
    expect(yt_music_api.headers['x-goog-pageid'], 'page-9');
    expect(yt_music_api.headers['x-goog-visitor-id'], 'visitor-9');
    expect(yt_music_api.headers['x-youtube-client-version'], '9.9.9');
    expect(yt_music_api.headers['authorization'], startsWith('SAPISIDHASH '));

    YouTubeCookieService.applySession(null);
    expect(yt_music_api.headers['cookie'], yt_music_api.defaultCookie);
    expect(yt_music_api.headers.containsKey('authorization'), isFalse);
    expect(yt_music_api.headers.containsKey('x-goog-pageid'), isFalse);
  });

  testWidgets('cookie screen saves and clears pasted cookies', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/') {
        return http.Response(
          '"LOGGED_IN":true,"SESSION_INDEX":"1",'
          '"INNERTUBE_CLIENT_VERSION":"1.20251006.03.00"',
          200,
        );
      }
      if (request.url.path.endsWith('/account/account_menu')) {
        return http.Response(
          jsonEncode({
            'activeAccountHeaderRenderer': {
              'accountName': {
                'runs': [
                  {'text': 'Alex'},
                ],
              },
              'email': {
                'runs': [
                  {'text': 'alex@example.com'},
                ],
              },
            },
          }),
          200,
        );
      }
      return http.Response('{}', 200);
    });
    final innertube = YouTubeInnertubeApi(client: client);
    YouTubeSyncService.instanceOverride = YouTubeSyncService.forTesting(
      innertube,
    );
    final settingsProvider = SettingsProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settingsProvider,
        child: const MaterialApp(home: YouTubeCookiesScreen()),
      ),
    );

    expect(find.text('Where to get YouTube cookies'), findsOneWidget);
    expect(find.text('No cookies set'), findsOneWidget);

    const cookie = 'SID=xyz; SAPISID=secret-token';
    await tester.enterText(find.byType(TextField), cookie);
    await tester.tap(find.text('Save cookies'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(settingsProvider.youtubeCookie, cookie);
    expect(yt_music_api.headers['cookie'], cookie);
    expect(yt_music_api.headers['authorization'], startsWith('SAPISIDHASH '));
    expect(YouTubeSyncService.instance.connectedEmail, 'alex@example.com');
    expect(find.text('Cookies saved on this device'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(settingsProvider.youtubeCookie, isNull);
    expect(yt_music_api.headers['cookie'], yt_music_api.defaultCookie);
    expect(YouTubeSyncService.instance.connectedEmail, isNull);
    expect(find.text('No cookies set'), findsOneWidget);
    client.close();
  });
}
