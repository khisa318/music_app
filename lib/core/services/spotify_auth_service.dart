import 'dart:async';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'spotify_auth_config.dart';

class SpotifyAuthException implements Exception {
  const SpotifyAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SpotifyAuthService {
  SpotifyAuthService._();

  static final SpotifyAuthService instance = SpotifyAuthService._();

  static const _refreshTokenKey = 'spotify_refresh_token';
  static const _scopes = <String>[
    'playlist-read-private',
    'playlist-read-collaborative',
    'user-library-read',
    'user-read-private',
  ];
  static const _serviceConfiguration = AuthorizationServiceConfiguration(
    authorizationEndpoint: 'https://accounts.spotify.com/authorize',
    tokenEndpoint: 'https://accounts.spotify.com/api/token',
  );

  final FlutterAppAuth _appAuth = FlutterAppAuth();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  String? _accessToken;
  DateTime? _accessTokenExpiration;
  Future<String?>? _accessTokenRequest;

  bool get isConfigured => SpotifyAuthConfig.isConfigured;

  Future<bool> get isConnected async =>
      _accessToken != null ||
      await _secureStorage.read(key: _refreshTokenKey) != null;

  Future<void> signIn() async {
    _ensureConfigured();
    final result = await _appAuth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        SpotifyAuthConfig.clientId,
        SpotifyAuthConfig.redirectUri,
        serviceConfiguration: _serviceConfiguration,
        scopes: _scopes,
      ),
    );

    final accessToken = result.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw const SpotifyAuthException(
        'Spotify sign-in completed without an access token.',
      );
    }

    final refreshToken = result.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _secureStorage.write(key: _refreshTokenKey, value: refreshToken);
    }
    _accessToken = accessToken;
    _accessTokenExpiration =
        result.accessTokenExpirationDateTime ??
        DateTime.now().add(const Duration(minutes: 55));
  }

  Future<String?> accessToken() {
    final existingRequest = _accessTokenRequest;
    if (existingRequest != null) return existingRequest;

    final request = _loadAccessToken();
    _accessTokenRequest = request;
    return request.whenComplete(() {
      if (identical(_accessTokenRequest, request)) {
        _accessTokenRequest = null;
      }
    });
  }

  Future<String?> _loadAccessToken() async {
    _ensureConfigured();
    final expiration = _accessTokenExpiration;
    final accessToken = _accessToken;
    if (accessToken != null &&
        expiration != null &&
        expiration.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return accessToken;
    }

    final refreshToken = await _secureStorage.read(key: _refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) return null;

    final result = await _appAuth.token(
      TokenRequest(
        SpotifyAuthConfig.clientId,
        SpotifyAuthConfig.redirectUri,
        serviceConfiguration: _serviceConfiguration,
        refreshToken: refreshToken,
        scopes: _scopes,
      ),
    );

    final refreshedAccessToken = result.accessToken;
    if (refreshedAccessToken == null || refreshedAccessToken.isEmpty) {
      throw const SpotifyAuthException(
        'Spotify did not return an access token while refreshing your session.',
      );
    }

    final rotatedRefreshToken = result.refreshToken;
    if (rotatedRefreshToken != null && rotatedRefreshToken.isNotEmpty) {
      await _secureStorage.write(
        key: _refreshTokenKey,
        value: rotatedRefreshToken,
      );
    }
    _accessToken = refreshedAccessToken;
    _accessTokenExpiration =
        result.accessTokenExpirationDateTime ??
        DateTime.now().add(const Duration(minutes: 55));
    return refreshedAccessToken;
  }

  Future<void> disconnect() async {
    _accessToken = null;
    _accessTokenExpiration = null;
    await _secureStorage.delete(key: _refreshTokenKey);
  }

  static String describeError(Object error) {
    if (error is SpotifyAuthException) return error.message;
    if (error is FlutterAppAuthUserCancelledException) {
      return 'Spotify sign-in was canceled.';
    }
    return 'Spotify sign-in failed: $error';
  }

  void _ensureConfigured() {
    if (isConfigured) return;
    throw const SpotifyAuthException(
      'Spotify sign-in is not configured. Rebuild with '
      '--dart-define=SPOTIFY_CLIENT_ID=<Spotify client id> and register '
      '${SpotifyAuthConfig.redirectUri} in your Spotify app settings.',
    );
  }
}
