class SpotifyAuthConfig {
  const SpotifyAuthConfig._();

  static const String clientId = String.fromEnvironment('SPOTIFY_CLIENT_ID');
  static const String redirectUri = 'com.khisa318.musix://spotify-auth';

  static bool get isConfigured => clientId.trim().isNotEmpty;
}
