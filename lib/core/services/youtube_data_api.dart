import 'dart:convert';
import 'dart:async';

import 'package:http/http.dart' as http;

import 'youtube_sync_api.dart';

export 'youtube_sync_api.dart'
    show YouTubePlaylistImport, YouTubeDataApiException;

class YouTubeDataApi implements YouTubeSyncApi {
  YouTubeDataApi({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  static const _baseUrl = 'www.googleapis.com';
  static const _playlistScope = 'https://www.googleapis.com/auth/youtube';

  final http.Client _client;
  final bool _ownsClient;

  static const playlistScope = _playlistScope;

  @override
  Future<List<YouTubePlaylistImport>> fetchMyPlaylists(String? token) async {
    final playlists = <YouTubePlaylistImport>[];
    String? pageToken;

    do {
      final query = <String, String>{
        'part': 'snippet,contentDetails',
        'mine': 'true',
        'maxResults': '50',
      };
      if (pageToken != null) query['pageToken'] = pageToken;
      final page = await _get('playlists', token, query);
      for (final item in _items(page)) {
        final id = item['id']?.toString().trim() ?? '';
        final snippet = _asMap(item['snippet']);
        final title = snippet['title']?.toString().trim() ?? '';
        if (id.isEmpty || title.isEmpty) continue;

        playlists.add(
          YouTubePlaylistImport(
            id: id,
            title: title,
            thumbnail: _thumbnail(snippet['thumbnails']),
            songs: await _fetchPlaylistSongs(id, token),
            etag: item['etag']?.toString() ?? '',
          ),
        );
      }
      pageToken = _nextPageToken(page);
    } while (pageToken != null);

    return playlists;
  }

  Future<List<Map<String, dynamic>>> _fetchPlaylistSongs(
    String playlistId,
    String? token,
  ) async {
    final songs = <Map<String, dynamic>>[];
    String? pageToken;

    do {
      final query = <String, String>{
        'part': 'snippet,contentDetails',
        'playlistId': playlistId,
        'maxResults': '50',
      };
      if (pageToken != null) query['pageToken'] = pageToken;
      final page = await _get('playlistItems', token, query);
      for (final item in _items(page)) {
        final snippet = _asMap(item['snippet']);
        final resource = _asMap(snippet['resourceId']);
        final contentDetails = _asMap(item['contentDetails']);
        final videoId =
            (resource['videoId'] ?? contentDetails['videoId'])
                ?.toString()
                .trim() ??
            '';
        final title = snippet['title']?.toString().trim() ?? '';
        if (videoId.isEmpty || title.isEmpty) continue;

        final channel =
            snippet['videoOwnerChannelTitle']?.toString() ??
            snippet['channelTitle']?.toString() ??
            '';
        songs.add({
          'id': videoId,
          'title': title,
          'artist': channel,
          'artists': [
            {'id': '', 'name': channel},
          ],
          'thumbnail': _thumbnail(snippet['thumbnails']),
          'duration': 0,
          'remotePlaylistItemId': item['id']?.toString(),
        });
      }
      pageToken = _nextPageToken(page);
    } while (pageToken != null);

    return songs;
  }

  @override
  Future<String> createPlaylist({
    String? token,
    required String title,
    String description = '',
    String privacyStatus = 'private',
  }) async {
    final body = await _post(
      'playlists',
      token,
      {'part': 'snippet,status'},
      {
        'snippet': {'title': title, 'description': description},
        'status': {'privacyStatus': privacyStatus},
      },
    );
    final id = body['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const YouTubeDataApiException(
        'YouTube did not return a playlist id.',
      );
    }
    return id;
  }

  @override
  Future<void> updatePlaylist({
    String? token,
    required String playlistId,
    required String title,
    String? description,
  }) async {
    final snippet = <String, dynamic>{'title': title};
    if (description != null) snippet['description'] = description;
    await _put(
      'playlists',
      token,
      {'part': 'snippet'},
      {'id': playlistId, 'snippet': snippet},
    );
  }

  @override
  Future<void> deletePlaylist({
    String? token,
    required String playlistId,
  }) async {
    await _delete('playlists', token, {'id': playlistId});
  }

  @override
  Future<String> addPlaylistItem({
    String? token,
    required String playlistId,
    required String videoId,
  }) async {
    final body = await _post(
      'playlistItems',
      token,
      {'part': 'snippet'},
      {
        'snippet': {
          'playlistId': playlistId,
          'resourceId': {'kind': 'youtube#video', 'videoId': videoId},
        },
      },
    );
    return body['id']?.toString().trim() ?? '';
  }

  @override
  Future<void> deletePlaylistItem({
    String? token,
    required String playlistId,
    required String playlistItemId,
  }) async {
    await _delete('playlistItems', token, {'id': playlistItemId});
  }

  @override
  Future<void> movePlaylistItem({
    String? token,
    required String playlistItemId,
    required String playlistId,
    required String videoId,
    required int position,
    List<String>? orderedRemoteItemIds,
  }) async {
    await _put(
      'playlistItems',
      token,
      {'part': 'snippet'},
      {
        'id': playlistItemId,
        'snippet': {
          'playlistId': playlistId,
          'position': position,
          'resourceId': {'kind': 'youtube#video', 'videoId': videoId},
        },
      },
    );
  }

  @override
  Future<void> movePlaylistItems({
    String? token,
    required String playlistId,
    required List<String> orderedRemoteItemIds,
  }) async {}

  Future<Map<String, dynamic>> _get(
    String resource,
    String? token,
    Map<String, String> query,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await _client
            .get(uri, headers: {'Authorization': 'Bearer $token'})
            .timeout(const Duration(seconds: 30));
        if (attempt < 2 &&
            (response.statusCode == 429 || response.statusCode >= 500)) {
          await Future<void>.delayed(
            Duration(milliseconds: 500 * (attempt + 1)),
          );
          continue;
        }
        return _decodeResponse(response);
      } on TimeoutException {
        if (attempt == 2) {
          throw const YouTubeDataApiException(
            'YouTube request timed out. Check your connection and try again.',
          );
        }
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
    throw const YouTubeDataApiException(
      'YouTube request failed after multiple retries.',
    );
  }

  Future<Map<String, dynamic>> _post(
    String resource,
    String? token,
    Map<String, String> query,
    Map<String, dynamic> payload,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.post(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );
    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _put(
    String resource,
    String? token,
    Map<String, String> query,
    Map<String, dynamic> payload,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.put(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );
    return _decodeResponse(response);
  }

  Future<void> _delete(
    String resource,
    String? token,
    Map<String, String> query,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 404) return;
    _decodeResponse(response, allowEmpty: true);
  }

  Map<String, dynamic> _decodeResponse(
    http.Response response, {
    bool allowEmpty = false,
  }) {
    if (allowEmpty && response.body.trim().isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const {};
      }
    }
    dynamic decoded;
    try {
      decoded = response.body.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } on FormatException {
      throw YouTubeDataApiException(
        'YouTube returned an unreadable response (${response.statusCode}).',
      );
    }
    if (decoded is! Map) {
      throw YouTubeDataApiException(
        'YouTube returned an unexpected response (${response.statusCode}).',
      );
    }
    final body = _asMap(decoded);

    if (response.statusCode == 401) {
      throw const YouTubeDataApiException(
        'Google authorization expired. Reconnect your account and try again.',
        requiresReconnect: true,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = _asMap(body['error']);
      final message = error['message']?.toString().trim();
      throw YouTubeDataApiException(
        message == null || message.isEmpty
            ? 'YouTube request failed (${response.statusCode}).'
            : 'YouTube request failed: $message',
      );
    }
    return body;
  }

  static List<Map<String, dynamic>> _items(Map<String, dynamic> response) {
    final items = response['items'];
    if (items == null) return const [];
    if (items is! List) {
      throw const YouTubeDataApiException(
        'YouTube returned an invalid playlist response.',
      );
    }
    return items.whereType<Map>().map(_asMap).toList();
  }

  static String? _nextPageToken(Map<String, dynamic> response) {
    final token = response['nextPageToken']?.toString().trim();
    return token == null || token.isEmpty ? null : token;
  }

  static String _thumbnail(dynamic thumbnails) {
    final variants = _asMap(thumbnails);
    for (final name in const ['high', 'medium', 'default']) {
      final url = _asMap(variants[name])['url']?.toString().trim();
      if (url != null && url.isNotEmpty) return url;
    }
    return '';
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return const {};
  }

  @override
  void close() {
    if (_ownsClient) _client.close();
  }
}
