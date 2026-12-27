import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:music_app/core/services/youtube_sync_service.dart';

void main() {
  test('describes Google client configuration errors with setup steps', () {
    final message = YouTubeSyncService.describeAuthError(
      const GoogleSignInException(
        code: GoogleSignInExceptionCode.clientConfigurationError,
        description: 'serverClientId must be provided on Android',
      ),
    );
    expect(message, contains('google-services.json'));
    expect(message, contains('--dart-define=GOOGLE_SERVER_CLIENT_ID'));
    expect(message, contains('serverClientId must be provided on Android'));
  });

  test('describes canceled sign-in without setup instructions', () {
    final message = YouTubeSyncService.describeAuthError(
      const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
    );
    expect(message, 'Google sign-in was canceled.');
  });
}
