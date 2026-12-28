import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'yt_music_api.dart' as yt_music_api;

class YouTubeSessionInfo {
  const YouTubeSessionInfo({
    required this.cookie,
    this.authUser = '0',
    this.pageId,
    this.dataSyncId,
    this.visitorData,
    this.clientVersion,
    this.displayName,
    this.email,
    this.loggedIn = true,
  });

  final String cookie;
  final String authUser;
  final String? pageId;
  final String? dataSyncId;
  final String? visitorData;
  final String? clientVersion;
  final String? displayName;
  final String? email;
  final bool loggedIn;
}

class YouTubeCookieService {
  YouTubeCookieService._();

  static const String storageKey = 'youtube_cookie';
  static const String musicOrigin = 'https://music.youtube.com';
  static const String webRemixClientVersion = '1.20251006.03.00';
  static const List<String> signingCookieNames = [
    'SAPISID',
    '__Secure-3PAPISID',
    '__Secure-1PAPISID',
  ];

  static FlutterSecureStorage? _storageOverride;

  @visibleForTesting
  static bool skipClientRefresh = false;

  @visibleForTesting
  static set storageOverride(FlutterSecureStorage? value) {
    _storageOverride = value;
  }

  static FlutterSecureStorage get _storage =>
      _storageOverride ?? const FlutterSecureStorage();

  static String? normalize(String? raw) {
    if (raw == null) return null;

    var text = raw.trim();
    if (text.isEmpty) return null;

    if (text.toLowerCase().startsWith('cookie:')) {
      text = text.substring('cookie:'.length).trim();
    }

    final pairs = <String>[];
    final seen = <String>{};

    void addPair(String part) {
      final pair = part.trim();
      final separator = pair.indexOf('=');
      if (separator <= 0) return;
      final name = pair.substring(0, separator).trim();
      final value = pair.substring(separator + 1).trim();
      if (name.isEmpty || seen.contains(name)) return;
      seen.add(name);
      pairs.add('$name=$value');
    }

    if (text.startsWith('[') || text.startsWith('{')) {
      try {
        final decoded = jsonDecode(text);
        final items = decoded is List
            ? decoded
            : decoded is Map && decoded['cookies'] is List
            ? decoded['cookies'] as List
            : const <Object?>[];

        for (final item in items) {
          if (item is! Map) continue;
          final domain = (item['domain'] as String?)?.toLowerCase() ?? '';
          if (domain.isNotEmpty &&
              !domain.contains('youtube.com') &&
              !domain.contains('google.com') &&
              !domain.contains('ytimg.com')) {
            continue;
          }
          final name = item['name']?.toString().trim() ?? '';
          final value = item['value']?.toString().trim() ?? '';
          if (name.isNotEmpty) addPair('$name=$value');
        }
        if (pairs.isNotEmpty) return pairs.join('; ');
      } catch (_) {
        // Fall through to plain-text parsing.
      }
    }

    for (final line in text.split(RegExp(r'[\r\n]+'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.startsWith('#') && !trimmed.startsWith('#HttpOnly_')) {
        continue;
      }

      if (trimmed.contains('\t')) {
        final columns = trimmed.split('\t');
        if (columns.length < 7) continue;
        final domain = columns[0].replaceFirst('#HttpOnly_', '').toLowerCase();
        if (!domain.contains('youtube.com') &&
            !domain.contains('google.com') &&
            !domain.contains('ytimg.com')) {
          continue;
        }
        addPair('${columns[5]}=${columns[6]}');
        continue;
      }

      for (final part in trimmed.split(';')) {
        addPair(part);
      }
    }

    return pairs.isEmpty ? null : pairs.join('; ');
  }

  static Map<String, String> cookiePairs(String? cookie) {
    final pairs = <String, String>{};
    if (cookie == null || cookie.trim().isEmpty) return pairs;

    for (final part in cookie.split(';')) {
      final separator = part.indexOf('=');
      if (separator <= 0) continue;
      final name = part.substring(0, separator).trim();
      final value = part.substring(separator + 1).trim();
      if (name.isNotEmpty && value.isNotEmpty) pairs[name] = value;
    }
    return pairs;
  }

  static String? signingSecret(String? cookie) {
    final pairs = cookiePairs(cookie);
    for (final name in signingCookieNames) {
      final value = pairs[name];
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  static bool hasApiSid(String? cookie) => signingSecret(cookie) != null;

  static String sapisidHash(
    String cookie, {
    String origin = musicOrigin,
    int? timestampSeconds,
  }) {
    final secret = signingSecret(cookie);
    if (secret == null) {
      throw const FormatException(
        'A SAPISID, __Secure-3PAPISID, or __Secure-1PAPISID cookie is required.',
      );
    }
    final timestamp =
        timestampSeconds ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final digest = sha1.convert(utf8.encode('$timestamp $secret $origin'));
    final hex = digest.toString();
    return 'SAPISIDHASH ${timestamp}_$hex';
  }

  static String authUserFromCookie(String? cookie) {
    final pairs = cookiePairs(cookie);
    final fromCookie = pairs['SESSION_INDEX'] ?? pairs['authuser'];
    if (fromCookie != null && RegExp(r'^\d+$').hasMatch(fromCookie)) {
      return fromCookie;
    }
    return '0';
  }

  static Map<String, String> signedHeaders(
    String cookie, {
    String? authUser,
    String? pageId,
    String? visitorData,
    String? clientVersion,
    String origin = musicOrigin,
  }) {
    final headers = <String, String>{
      'origin': origin,
      'x-origin': origin,
      'referer': '$origin/',
      'x-youtube-client-name': '67',
      'x-youtube-client-version': clientVersion ?? webRemixClientVersion,
      'x-goog-authuser': authUser ?? authUserFromCookie(cookie),
      'cookie': cookie,
    };
    final secret = signingSecret(cookie);
    if (secret != null) {
      headers['authorization'] = sapisidHash(cookie, origin: origin);
    }
    if (pageId != null && pageId.isNotEmpty) {
      headers['x-goog-pageid'] = pageId;
    }
    if (visitorData != null && visitorData.isNotEmpty) {
      headers['x-goog-visitor-id'] = visitorData;
    }
    return headers;
  }

  static void applySession(YouTubeSessionInfo? info) {
    if (info == null) {
      yt_music_api.setYouTubeMusicCookie(null);
      return;
    }
    yt_music_api.setYouTubeMusicSession(
      cookie: info.cookie,
      authUser: info.authUser,
      pageId: info.pageId,
      visitorData: info.visitorData,
      clientVersion: info.clientVersion,
    );
  }

  static Future<void> applySessionToClient(YouTubeSessionInfo? info) {
    return applyToYtMusicClient(info?.cookie);
  }

  static Future<String?> readStored() async {
    try {
      final stored = await _storage
          .read(key: storageKey)
          .timeout(const Duration(seconds: 2));
      return normalize(stored);
    } catch (e) {
      debugPrint('YouTube cookie read failed: $e');
      return null;
    }
  }

  static Future<void> writeStored(String? cookie) async {
    final normalized = normalize(cookie);
    try {
      if (normalized == null) {
        await _storage
            .delete(key: storageKey)
            .timeout(const Duration(seconds: 2));
      } else {
        await _storage
            .write(key: storageKey, value: normalized)
            .timeout(const Duration(seconds: 2));
      }
    } catch (e) {
      debugPrint('YouTube cookie save failed: $e');
    }
  }

  static void applyToYtMusicApi(String? cookie) {
    yt_music_api.setYouTubeMusicCookie(normalize(cookie));
  }

  static Future<void> applyToYtMusicClient(String? cookie) async {
    if (skipClientRefresh) return;
    try {
      final ytMusic = YTMusic();
      await ytMusic.cookieJar.deleteAll();
      ytMusic.hasInitialized = false;
      await ytMusic
          .initialize(cookies: normalize(cookie), hl: 'en')
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('YTMusic cookie refresh failed: $e');
    }
  }
}
