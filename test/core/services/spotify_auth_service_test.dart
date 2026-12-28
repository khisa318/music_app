import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/services/spotify_auth_service.dart';

void main() {
  group('SpotifyAuthService.extractSpDcCookie', () {
    test('extracts sp_dc from a cookie header', () {
      expect(
        SpotifyAuthService.extractSpDcCookie(
          'sp_t=other; sp_dc=session%3Dtoken; sp_key=extra',
        ),
        'session%3Dtoken',
      );
    });

    test('returns null when the session cookie is absent or empty', () {
      expect(SpotifyAuthService.extractSpDcCookie('sp_t=other'), isNull);
      expect(SpotifyAuthService.extractSpDcCookie('sp_dc='), isNull);
    });
  });
}
