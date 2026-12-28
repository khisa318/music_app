import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/services/spotify_auth_service.dart';

void main() {
  group('SpotifyAuthService.extractSpDcCookie', () {
    test('extracts sp_dc from a cookie header', () {
      expect(
        SpotifyAuthService.extractSpDcCookie(
          'Cookie: sp_t=other; sp_dc=session%3Dtoken; sp_key=extra',
        ),
        'session%3Dtoken',
      );
    });

    test('extracts sp_dc from a browser JSON export', () {
      const jsonExport = '''
[
  {"domain":".spotify.com","name":"sp_t","value":"other"},
  {"domain":".spotify.com","name":"sp_dc","value":"session-token"}
]
''';

      expect(SpotifyAuthService.extractSpDcCookie(jsonExport), 'session-token');
    });

    test('extracts sp_dc from a Netscape cookies.txt export', () {
      const netscape =
          '# Netscape HTTP Cookie File\n'
          '#HttpOnly_.spotify.com\tTRUE\t/\tTRUE\t1800000000\tsp_dc\t'
          'session-token\n'
          '.example.com\tTRUE\t/\tTRUE\t1800000000\tsp_dc\twrong-domain\n';

      expect(SpotifyAuthService.extractSpDcCookie(netscape), 'session-token');
    });

    test('returns null when the session cookie is absent or empty', () {
      expect(SpotifyAuthService.extractSpDcCookie('sp_t=other'), isNull);
      expect(SpotifyAuthService.extractSpDcCookie('sp_dc='), isNull);
    });
  });
}
