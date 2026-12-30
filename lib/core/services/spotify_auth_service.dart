import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'spotify_sync_service.dart';
import 'spotify_web_token_harvester.dart';

class SpotifyAuthException implements Exception {
  const SpotifyAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SpotifyAuthService implements SpotifySyncAuth {
  SpotifyAuthService._();

  static final SpotifyAuthService instance = SpotifyAuthService._();

  static const _sessionCookieKey = 'spotify_sp_dc_cookie';
  static const _legacyRefreshTokenKey = 'spotify_refresh_token';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final SpotifyWebTokenHarvester _tokenHarvester = SpotifyWebTokenHarvester();
  final Dio _spotifyDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      responseType: ResponseType.plain,
      headers: const {
        'Accept': '*/*',
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
      },
    ),
  );

  String? _accessToken;
  DateTime? _accessTokenExpiration;
  String? _clientId;
  String? _clientToken;
  DateTime? _clientTokenExpiration;
  _SpotifyClientSession? _clientSession;
  Future<String?>? _accessTokenRequest;
  Future<String>? _clientTokenRequest;

  Future<bool> get isConnected async =>
      _accessToken != null ||
      await _secureStorage.read(key: _sessionCookieKey) != null;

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
    _clientId = token.clientId;
    _clientToken = null;
    _clientTokenExpiration = null;
    _clientSession = null;
  }

  @override
  Future<SpotifyAuthTokens?> tokens() async {
    final access = await accessToken();
    if (access == null) return null;
    return SpotifyAuthTokens(
      accessToken: access,
      clientToken: await _loadClientToken(),
    );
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
    if (spDc == null || spDc.isEmpty) return null;
    final token = await _requestWebPlayerToken(spDc);
    if (_clientId != token.clientId) {
      _clientToken = null;
      _clientTokenExpiration = null;
    }
    _accessToken = token.accessToken;
    _accessTokenExpiration = token.expiresAt;
    _clientId = token.clientId;
    return token.accessToken;
  }

  Future<void> disconnect() async {
    _accessToken = null;
    _accessTokenExpiration = null;
    _clientId = null;
    _clientToken = null;
    _clientTokenExpiration = null;
    _clientSession = null;
    _accessTokenRequest = null;
    _clientTokenRequest = null;
    await Future.wait([
      _secureStorage.delete(key: _sessionCookieKey),
      _secureStorage.delete(key: _legacyRefreshTokenKey),
    ]);
  }

  Future<_SpotifyWebPlayerToken> _requestWebPlayerToken(String spDc) async {
    try {
      final token = await _tokenHarvester.harvest(spDc);
      return _SpotifyWebPlayerToken(
        token.accessToken,
        token.expiresAt,
        token.clientId,
      );
    } on SpotifyWebTokenException catch (error) {
      throw SpotifyAuthException(error.message);
    }
  }

  Future<String> _loadClientToken() {
    final existing = _clientTokenRequest;
    if (existing != null) return existing;
    final request = _requestClientToken();
    _clientTokenRequest = request;
    return request.whenComplete(() {
      if (identical(_clientTokenRequest, request)) {
        _clientTokenRequest = null;
      }
    });
  }

  Future<String> _requestClientToken() async {
    final expiration = _clientTokenExpiration;
    final cached = _clientToken;
    if (cached != null &&
        expiration != null &&
        expiration.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return cached;
    }

    final clientId = _clientId;
    if (clientId == null || clientId.isEmpty) {
      throw const SpotifyAuthException(
        'Spotify did not provide the web player client ID. Sign in again.',
      );
    }
    final session = await _loadClientSession();
    final payload = {
      'client_data': {
        'client_version': session.clientVersion,
        'client_id': clientId,
        'js_sdk_data': {
          'device_brand': 'unknown',
          'device_model': 'unknown',
          'os': 'android',
          'os_version': Platform.operatingSystemVersion,
          'device_id': session.deviceId,
          'device_type': 'smartphone',
        },
      },
    };

    final Response<dynamic> response;
    try {
      response = await _spotifyDio.post<dynamic>(
        'https://clienttoken.spotify.com/v1/clienttoken',
        data: payload,
        options: Options(
          responseType: ResponseType.json,
          contentType: 'application/json',
          headers: {'Accept': 'application/json'},
        ),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      throw SpotifyAuthException(
        status == null
            ? 'Could not prepare your Spotify library session. Check your connection.'
            : 'Could not prepare your Spotify library session (HTTP $status).',
      );
    }

    final data = response.data;
    final granted = data is Map ? data['granted_token'] : null;
    final token = granted is Map ? granted['token'] : null;
    if (data is! Map ||
        data['response_type'] != 'RESPONSE_GRANTED_TOKEN_RESPONSE' ||
        token is! String ||
        token.isEmpty) {
      throw const SpotifyAuthException(
        'Spotify did not grant a library session token. Sign in again.',
      );
    }

    final ttl = granted['expires_after_seconds'];
    final ttlSeconds = ttl is num ? ttl.toInt() : int.tryParse('$ttl') ?? 3600;
    _clientToken = token;
    _clientTokenExpiration = DateTime.now().add(Duration(seconds: ttlSeconds));
    return token;
  }

  Future<_SpotifyClientSession> _loadClientSession() async {
    final cached = _clientSession;
    if (cached != null) return cached;

    final Response<String> response;
    try {
      response = await _spotifyDio.get<String>(
        'https://open.spotify.com/',
        options: Options(
          headers: {
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
        ),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      throw SpotifyAuthException(
        status == null
            ? 'Could not load Spotify web player settings. Check your connection.'
            : 'Could not load Spotify web player settings (HTTP $status).',
      );
    }

    final html = response.data ?? '';
    final config = RegExp(
      r'<script id="appServerConfig" type="text/plain">([^<]+)</script>',
    ).firstMatch(html);
    if (config == null) {
      throw const SpotifyAuthException(
        'Spotify did not return its web player settings. Try again later.',
      );
    }

    final Map<String, dynamic> configData;
    try {
      configData =
          jsonDecode(utf8.decode(base64.decode(config.group(1)!)))
              as Map<String, dynamic>;
    } on FormatException {
      throw const SpotifyAuthException(
        'Spotify returned invalid web player settings.',
      );
    } on TypeError {
      throw const SpotifyAuthException(
        'Spotify returned invalid web player settings.',
      );
    }
    final clientVersion = configData['clientVersion'];
    if (clientVersion is! String || clientVersion.isEmpty) {
      throw const SpotifyAuthException(
        'Spotify did not return its web player version.',
      );
    }

    final setCookies = response.headers['set-cookie'] ?? const <String>[];
    final deviceIds = setCookies
        .map((value) => RegExp(r'(?:^|;\s*)sp_t=([^;]+)').firstMatch(value))
        .whereType<RegExpMatch>()
        .map((match) => match.group(1))
        .whereType<String>()
        .toList();
    final session = _SpotifyClientSession(
      clientVersion: clientVersion,
      deviceId: deviceIds.isEmpty ? _newDeviceId() : deviceIds.first,
    );
    _clientSession = session;
    return session;
  }

  static String _newDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }

  static String describeError(Object error) {
    if (error is SpotifyAuthException) return error.message;
    return 'Spotify sign-in failed: $error';
  }
}

class _SpotifyWebPlayerToken {
  const _SpotifyWebPlayerToken(this.accessToken, this.expiresAt, this.clientId);

  final String accessToken;
  final DateTime expiresAt;
  final String clientId;
}

class _SpotifyClientSession {
  const _SpotifyClientSession({
    required this.clientVersion,
    required this.deviceId,
  });

  final String clientVersion;
  final String deviceId;
}

class SpotifyAuthTokens {
  const SpotifyAuthTokens({
    required this.accessToken,
    required this.clientToken,
  });

  final String accessToken;
  final String clientToken;
}
