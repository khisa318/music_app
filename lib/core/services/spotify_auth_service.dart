import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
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

  static const _sessionCookieKey = 'spotify_sp_dc_cookie';
  static const _refreshTokenKey = 'spotify_refresh_token';
  static const _webPlayerTokenUrl = 'https://open.spotify.com/get_access_token';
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
  final Dio _webDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      responseType: ResponseType.json,
      headers: const {
        'Accept': 'application/json',
        'Origin': 'https://open.spotify.com',
        'Referer': 'https://open.spotify.com/',
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36',
      },
    ),
  );

  String? _accessToken;
  DateTime? _accessTokenExpiration;
  Future<String?>? _accessTokenRequest;

  bool get isConfigured => SpotifyAuthConfig.isConfigured;

  Future<bool> get isConnected async =>
      _accessToken != null ||
      await _secureStorage.read(key: _sessionCookieKey) != null ||
      await _secureStorage.read(key: _refreshTokenKey) != null;

  static String? extractSpDcCookie(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;

    String? validValue(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      if (trimmed.isEmpty ||
          trimmed.contains('\r') ||
          trimmed.contains('\n') ||
          trimmed.contains(';')) {
        return null;
      }
      return trimmed;
    }

    String? fromJsonItem(Object? item) {
      if (item is! Map ||
          item['name']?.toString() != 'sp_dc' ||
          !_isSpotifyDomain(item['domain']?.toString())) {
        return null;
      }
      return validValue(item['value']);
    }

    if (text.startsWith('[') || text.startsWith('{')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map && decoded['sp_dc'] is String) {
          final directValue = validValue(decoded['sp_dc']);
          if (directValue != null) return directValue;
        }
        final items = decoded is List
            ? decoded
            : decoded is Map && decoded['cookies'] is List
            ? decoded['cookies'] as List
            : const <Object?>[];
        for (final item in items) {
          final value = fromJsonItem(item);
          if (value != null) return value;
        }
      } on FormatException {
        // Continue with cookie-header and Netscape parsing.
      }
    }

    for (final line in text.split(RegExp(r'[\r\n]+'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty ||
          (trimmed.startsWith('#') && !trimmed.startsWith('#HttpOnly_'))) {
        continue;
      }

      if (trimmed.contains('\t')) {
        final columns = trimmed.split('\t');
        if (columns.length >= 7 &&
            _isSpotifyDomain(
              columns[0].replaceFirst('#HttpOnly_', '').trim(),
            ) &&
            columns[5].trim() == 'sp_dc') {
          final value = validValue(columns[6]);
          if (value != null) return value;
        }
        continue;
      }

      final cookieLine = trimmed.toLowerCase().startsWith('cookie:')
          ? trimmed.substring('cookie:'.length).trim()
          : trimmed;
      for (final part in cookieLine.split(';')) {
        final separator = part.indexOf('=');
        if (separator <= 0 || part.substring(0, separator).trim() != 'sp_dc') {
          continue;
        }
        return validValue(part.substring(separator + 1));
      }
    }
    return null;
  }

  static bool _isSpotifyDomain(String? domain) {
    final normalized = domain?.toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    return normalized == 'spotify.com' ||
        (normalized?.endsWith('.spotify.com') ?? false);
  }

  Future<void> connectWithCookie(String cookieHeader) async {
    final spDc = extractSpDcCookie(cookieHeader);
    if (spDc == null) {
      throw const SpotifyAuthException(
        'Spotify did not provide a valid session cookie. Sign in again.',
      );
    }

    final token = await _requestWebPlayerToken(spDc);
    await _secureStorage.write(key: _sessionCookieKey, value: spDc);
    _accessToken = token.accessToken;
    _accessTokenExpiration = token.expiresAt;
  }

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
    await _secureStorage.delete(key: _sessionCookieKey);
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
    final expiration = _accessTokenExpiration;
    final accessToken = _accessToken;
    if (accessToken != null &&
        expiration != null &&
        expiration.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return accessToken;
    }

    final spDc = await _secureStorage.read(key: _sessionCookieKey);
    if (spDc != null && spDc.isNotEmpty) {
      final token = await _requestWebPlayerToken(spDc);
      _accessToken = token.accessToken;
      _accessTokenExpiration = token.expiresAt;
      return token.accessToken;
    }

    final refreshToken = await _secureStorage.read(key: _refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) return null;
    _ensureConfigured();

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
    await Future.wait([
      _secureStorage.delete(key: _sessionCookieKey),
      _secureStorage.delete(key: _refreshTokenKey),
    ]);
  }

  Future<_SpotifyWebPlayerToken> _requestWebPlayerToken(String spDc) async {
    final Response<dynamic> response;
    try {
      response = await _webDio.get<dynamic>(
        _webPlayerTokenUrl,
        queryParameters: const {
          'reason': 'transport',
          'productType': 'web_player',
        },
        options: Options(headers: {'Cookie': 'sp_dc=$spDc'}),
      );
    } on DioException {
      throw const SpotifyAuthException(
        'Could not refresh your Spotify session. Sign in again and retry.',
      );
    }

    final data = response.data;
    if (data is! Map) {
      throw const SpotifyAuthException(
        'Spotify returned an invalid session response. Sign in again.',
      );
    }

    final accessToken = data['accessToken'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const SpotifyAuthException(
        'Spotify did not return an access token. Sign in again.',
      );
    }

    final expirationValue = data['accessTokenExpirationTimestampMs'];
    final expirationMs = expirationValue is num
        ? expirationValue.toInt()
        : int.tryParse('$expirationValue');
    final expiresAt = expirationMs == null
        ? DateTime.now().add(const Duration(minutes: 30))
        : DateTime.fromMillisecondsSinceEpoch(expirationMs);
    return _SpotifyWebPlayerToken(accessToken, expiresAt);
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

class _SpotifyWebPlayerToken {
  const _SpotifyWebPlayerToken(this.accessToken, this.expiresAt);

  final String accessToken;
  final DateTime expiresAt;
}
