import 'dart:convert';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'yt_music_api.dart' as yt_music_api;

class YouTubeCookieService {
  YouTubeCookieService._();

  static const String storageKey = 'youtube_cookie';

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
