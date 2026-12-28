import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class StreamProvider {
  final bool playable;
  final List<Audio>? audioFormats;

  final String statusMSG;
  final String errorType;

  StreamProvider({
    required this.playable,
    this.audioFormats,
    this.statusMSG = '',
    this.errorType = '',
  });

  static Future<StreamProvider> fetch(String videoId, {String? cookie}) async {
    final yt = YoutubeExplode(
      httpClient: cookie != null && cookie.isNotEmpty
          ? _CookieYoutubeHttpClient(cookie)
          : null,
    );

    try {
      debugPrint('StreamProvider.fetch: fetching manifest for $videoId');

      final manifest = await yt.videos.streamsClient.getManifest(videoId);
      final formats = _mapAudio(manifest.audioOnly);
      if (formats.isEmpty) {
        return StreamProvider(
          playable: false,
          statusMSG: 'YouTube did not provide a playable audio stream.',
          errorType: 'no_audio',
        );
      }

      return StreamProvider(
        playable: true,
        statusMSG: 'OK',
        audioFormats: formats,
      );
    } catch (e, st) {
      debugPrint('StreamProvider.fetch: unexpected exception: $e\n$st');

      return _failureResult(e, botCheckDetected: _isBotCheck(e));
    } finally {
      yt.close();
    }
  }

  static List<Audio> _mapAudio(Iterable<AudioOnlyStreamInfo> audio) {
    try {
      final formats = <Audio>[];

      for (final e in audio) {
        formats.add(
          Audio(
            itag: e.tag,
            audioCodec: e.audioCodec.contains('mp') ? Codec.mp4a : Codec.opus,
            bitrate: e.bitrate.bitsPerSecond,
            duration: 0,
            loudnessDb: 0.0,
            url: e.url.toString(),
            size: e.size.totalBytes,
          ),
        );
      }

      return formats;
    } catch (e) {
      throw _AudioMappingException(e.toString());
    }
  }

  /// True when the failure looks like YouTube's bot / sign-in check or a rate
  /// limit rather than a genuinely unavailable video.
  static bool _isBotCheck(Object? error) {
    final text = error?.toString().toLowerCase() ?? '';

    return text.contains('not a bot') ||
        text.contains('confirm you') ||
        text.contains('sign in to') ||
        text.contains('login_required') ||
        text.contains('login required') ||
        text.contains('rate limit') ||
        text.contains('too many requests') ||
        text.contains('429') ||
        text.contains('/sorry/');
  }

  static StreamProvider _failureResult(
    Object? error, {
    required bool botCheckDetected,
  }) {
    if (botCheckDetected || error is RequestLimitExceededException) {
      return StreamProvider(
        playable: false,
        statusMSG:
            'YouTube requires verification or is rate-limiting this request. '
            'MusiX cannot complete or bypass that check. Try again later, or '
            'play this song in YouTube\'s official app.',
        errorType: 'bot_check',
      );
    }

    if (error is SocketException) {
      return StreamProvider(
        playable: false,
        statusMSG: 'Unable to connect to the internet.',
        errorType: 'network',
      );
    }

    if (error is VideoUnavailableException) {
      return StreamProvider(
        playable: false,
        statusMSG: 'This song is currently unavailable.',
        errorType: 'unavailable',
      );
    }

    if (error is VideoUnplayableException) {
      return StreamProvider(
        playable: false,
        statusMSG: 'This song cannot be played.',
        errorType: 'unplayable',
      );
    }

    if (error is VideoRequiresPurchaseException) {
      return StreamProvider(
        playable: false,
        statusMSG: 'This song requires a purchase.',
        errorType: 'purchase_required',
      );
    }

    if (error is _AudioMappingException) {
      return StreamProvider(
        playable: false,
        statusMSG: 'Unable to process the audio stream.',
        errorType: 'mapping_error',
      );
    }

    if (error is YoutubeExplodeException) {
      return StreamProvider(
        playable: false,
        statusMSG: 'Unable to load this song.',
        errorType: 'youtube_error',
      );
    }

    return StreamProvider(
      playable: false,
      statusMSG: 'Unable to play this song right now.',
      errorType: 'unknown',
    );
  }

  Audio? get highestQualityAudio {
    if (audioFormats == null || audioFormats!.isEmpty) {
      return null;
    }

    return audioFormats!.lastWhere(
      (item) => item.itag == 251 || item.itag == 140,
      orElse: () => audioFormats!.first,
    );
  }

  Audio? get highestBitrateMp4aAudio {
    if (audioFormats == null || audioFormats!.isEmpty) {
      return null;
    }

    return audioFormats!.lastWhere(
      (item) => item.itag == 140 || item.itag == 139,
      orElse: () => audioFormats!.first,
    );
  }

  Audio? get highestBitrateOpusAudio {
    if (audioFormats == null || audioFormats!.isEmpty) {
      return null;
    }

    return audioFormats!.lastWhere(
      (item) => item.itag == 251 || item.itag == 250,
      orElse: () => audioFormats!.first,
    );
  }

  Audio? get lowQualityAudio {
    if (audioFormats == null || audioFormats!.isEmpty) {
      return null;
    }

    return audioFormats!.lastWhere(
      (item) => item.itag == 249 || item.itag == 139,
      orElse: () => audioFormats!.first,
    );
  }
}

class _CookieYoutubeHttpClient extends YoutubeHttpClient {
  _CookieYoutubeHttpClient(this.cookie);

  final String cookie;

  static const _origin = 'https://www.youtube.com';
  static const _signingCookieNames = [
    'SAPISID',
    '__Secure-3PAPISID',
    '__Secure-1PAPISID',
  ];

  String? get _signingSecret {
    for (final part in cookie.split(';')) {
      final separator = part.indexOf('=');
      if (separator <= 0) continue;
      final name = part.substring(0, separator).trim();
      final value = part.substring(separator + 1).trim();
      if (_signingCookieNames.contains(name) && value.isNotEmpty) return value;
    }
    return null;
  }

  String get _authUser {
    for (final part in cookie.split(';')) {
      final separator = part.indexOf('=');
      if (separator <= 0) continue;
      final name = part.substring(0, separator).trim();
      final value = part.substring(separator + 1).trim();
      if ((name == 'SESSION_INDEX' || name == 'authuser') &&
          RegExp(r'^\d+$').hasMatch(value)) {
        return value;
      }
    }
    return '0';
  }

  String? get _sapisidHash {
    final secret = _signingSecret;
    if (secret == null) return null;
    final timestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final digest = sha1.convert(utf8.encode('$timestamp $secret $_origin'));
    return 'SAPISIDHASH ${timestamp}_$digest';
  }

  @override
  Map<String, String> get headers {
    final authorization = _sapisidHash;
    final result = <String, String>{
      ...YoutubeHttpClient.defaultHeaders,
      'cookie': cookie,
      'origin': _origin,
      'x-origin': _origin,
      'x-goog-authuser': _authUser,
      'x-youtube-client-name': '67',
      'x-youtube-client-version': '1.20251006.03.00',
    };
    if (authorization != null) result['authorization'] = authorization;
    return result;
  }
}

class _AudioMappingException implements Exception {
  final String message;

  _AudioMappingException(this.message);

  @override
  String toString() => 'AudioMappingException: $message';
}

class Audio {
  final int itag;
  final Codec audioCodec;
  final int bitrate;
  final int duration;
  final int size;
  final double loudnessDb;
  final String url;

  Audio({
    required this.itag,
    required this.audioCodec,
    required this.bitrate,
    required this.duration,
    required this.loudnessDb,
    required this.url,
    required this.size,
  });

  Map<String, dynamic> toJson() => {
    'itag': itag,
    'audioCodec': audioCodec.toString(),
    'url': url,
    'bitrate': bitrate,
    'loudnessDb': loudnessDb,
    'approxDurationMs': duration,
    'size': size,
  };

  factory Audio.fromJson(dynamic json) {
    return Audio(
      audioCodec: (json['audioCodec'] as String).contains('mp4a')
          ? Codec.mp4a
          : Codec.opus,
      itag: json['itag'],
      duration: json['approxDurationMs'] ?? 0,
      bitrate: json['bitrate'] ?? 0,
      loudnessDb: (json['loudnessDb'])?.toDouble() ?? 0.0,
      url: json['url'],
      size: json['size'] ?? 0,
    );
  }
}

enum Codec { mp4a, opus }
