import 'dart:convert';

import 'package:http/http.dart' as http;

class YouTubePlaylistImport {
  const YouTubePlaylistImport({
    required this.id,
    required this.title,
    required this.thumbnail,
    required this.songs,
    this.etag = '',
  });

  final String id;
  final String title;
  final String thumbnail;
  final List<Map<String, dynamic>> songs;
  final String etag;
}

class YouTubeDataApiException implements Exception {
  const YouTubeDataApiException(this.message, {this.requiresReconnect = false});

  final String message;
  final bool requiresReconnect;

  @override
  String toString() => message;
}

class YouTubeDataApi {
  YouTubeDataApi({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  static const _baseUrl = 'www.googleapis.com';
  static const _playlistScope = 'https://www.googleapis.com/auth/youtube';

  final http.Client _client;
  final bool _ownsClient;

  static const playlistScope = _playlistScope;

  Future<List<YouTubePlaylistImport>> fetchMyPlaylists(
    String accessToken,
  ) async {
    final playlists = <YouTubePlaylistImport>[];
    String? pageToken;

    do {
      final query = <String, String>{
        'part': 'snippet,contentDetails',
        'mine': 'true',
        'maxResults': '50',
      };
      if (pageToken != null) query['pageToken'] = pageToken;
      final page = await _get('playlists', accessToken, query);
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
            songs: await _fetchPlaylistSongs(id, accessToken),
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
    String accessToken,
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
      final page = await _get('playlistItems', accessToken, query);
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

  Future<String> createPlaylist({
    required String accessToken,
    required String title,
    String description = '',
    String privacyStatus = 'private',
  }) async {
    final body = await _post(
      'playlists',
      accessToken,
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

  Future<void> updatePlaylist({
    required String accessToken,
    required String playlistId,
    required String title,
    String? description,
  }) async {
    final snippet = <String, dynamic>{'title': title};
    if (description != null) snippet['description'] = description;
    await _put(
      'playlists',
      accessToken,
      {'part': 'snippet'},
      {'id': playlistId, 'snippet': snippet},
    );
  }

  Future<void> deletePlaylist({
    required String accessToken,
    required String playlistId,
  }) async {
    await _delete('playlists', accessToken, {'id': playlistId});
  }

  Future<String> addPlaylistItem({
    required String accessToken,
    required String playlistId,
    required String videoId,
  }) async {
    final body = await _post(
      'playlistItems',
      accessToken,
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

  Future<void> deletePlaylistItem({
    required String accessToken,
    required String playlistItemId,
  }) async {
    await _delete('playlistItems', accessToken, {'id': playlistItemId});
  }

  Future<void> movePlaylistItem({
    required String accessToken,
    required String playlistItemId,
    required String playlistId,
    required String videoId,
    required int position,
  }) async {
    await _put(
      'playlistItems',
      accessToken,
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

  Future<Map<String, dynamic>> _get(
    String resource,
    String accessToken,
    Map<String, String> query,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _post(
    String resource,
    String accessToken,
    Map<String, String> query,
    Map<String, dynamic> payload,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.post(
      uri,
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );
    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _put(
    String resource,
    String accessToken,
    Map<String, String> query,
    Map<String, dynamic> payload,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.put(
      uri,
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );
    return _decodeResponse(response);
  }

  Future<void> _delete(
    String resource,
    String accessToken,
    Map<String, String> query,
  ) async {
    final uri = Uri.https(_baseUrl, '/youtube/v3/$resource', query);
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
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

  void close() {
    if (_ownsClient) _client.close();
  }
}
