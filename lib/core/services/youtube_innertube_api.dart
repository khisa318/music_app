import 'dart:convert';
import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../utils/duration_utils.dart';
import 'youtube_cookie_service.dart';
import 'youtube_sync_api.dart';

class YouTubeInnertubeApi implements YouTubeSyncApi {
  YouTubeInnertubeApi({http.Client? client, this.session})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  static final YouTubeInnertubeApi instance = YouTubeInnertubeApi();

  static const String _host = 'music.youtube.com';
  static const String _basePath = '/youtubei/v1/';
  static const List<String> _libraryBrowseIds = [
    'FEmusic_liked_playlists',
    'FEmusic_library_privately_owned_playlists',
  ];
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36';

  static final RegExp _loggedInConfig = RegExp(
    r'''"LOGGED_IN"\s*:\s*(true|false)''',
  );
  static final RegExp _sessionIndexConfig = RegExp(
    r'''"SESSION_INDEX"\s*:\s*"?(\d+)''',
  );
  static final RegExp _pageIdConfig = RegExp(
    r'''"DELEGATED_SESSION_ID"\s*:\s*"([^"]+)"''',
  );
  static final RegExp _dataSyncIdConfig = RegExp(
    r'''"DATASYNC_ID"\s*:\s*"([^"]+)"''',
  );
  static final RegExp _visitorDataConfig = RegExp(
    r'''"VISITOR_DATA"\s*:\s*"([^"]+)"''',
  );
  static final RegExp _clientVersionConfig = RegExp(
    r'''"INNERTUBE_CLIENT_VERSION"\s*:\s*"([^"]+)"''',
  );

  final http.Client _client;
  final bool _ownsClient;
  YouTubeSessionInfo? session;

  void setSession(YouTubeSessionInfo? info) {
    session = info;
    YouTubeCookieService.applySession(info);
  }

  Map<String, dynamic> _context({YouTubeSessionInfo? info}) {
    final activeInfo = info ?? session;
    final client = <String, dynamic>{
      'clientName': 'WEB_REMIX',
      'clientVersion':
          activeInfo?.clientVersion ??
          YouTubeCookieService.webRemixClientVersion,
      'hl': 'en',
    };
    final visitorData = activeInfo?.visitorData;
    if (visitorData != null && visitorData.isNotEmpty) {
      client['visitorData'] = visitorData;
    }
    return {
      'context': {
        'client': client,
        'user': {'lockedSafetyMode': false},
        'request': {'useSsl': true},
      },
    };
  }

  Map<String, String> _headers(String? cookie, {YouTubeSessionInfo? info}) {
    final headers = <String, String>{
      'content-type': 'application/json',
      'user-agent': _userAgent,
    };
    final activeInfo = info ?? session;
    final activeCookie = cookie ?? activeInfo?.cookie;
    if (activeCookie != null && YouTubeCookieService.hasApiSid(activeCookie)) {
      headers.addAll(
        YouTubeCookieService.signedHeaders(
          activeCookie,
          authUser: activeInfo?.authUser,
          pageId: activeInfo?.pageId,
          visitorData: activeInfo?.visitorData,
          clientVersion: activeInfo?.clientVersion,
        ),
      );
    }
    return headers;
  }

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body, {
    String? cookie,
    YouTubeSessionInfo? info,
  }) async {
    final uri = Uri.https(_host, '$_basePath$endpoint', {
      'prettyPrint': 'false',
    });
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await _client
            .post(
              uri,
              headers: _headers(cookie, info: info),
              body: jsonEncode({..._context(info: info), ...body}),
            )
            .timeout(const Duration(seconds: 30));
        if (attempt < 2 &&
            (response.statusCode == 429 || response.statusCode >= 500)) {
          await Future<void>.delayed(
            Duration(milliseconds: 500 * (attempt + 1)),
          );
          continue;
        }
        return _decode(response);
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

  Future<Map<String, dynamic>> _getShell(String cookie) async {
    final response = await _client.get(
      Uri.https(_host, '/'),
      headers: {
        ...YouTubeCookieService.signedHeaders(cookie),
        'user-agent': _userAgent,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw YouTubeDataApiException(
        'YouTube sign-in check failed (${response.statusCode}).',
        requiresReconnect: response.statusCode == 401,
      );
    }
    return {'html': response.body};
  }

  Map<String, dynamic> _decode(http.Response response) {
    final text = response.body.startsWith(")]}'")
        ? response.body.substring(4).trim()
        : response.body.trim();

    Map<String, dynamic> decoded;
    try {
      decoded = text.isEmpty ? <String, dynamic>{} : _asMap(jsonDecode(text));
    } on FormatException {
      throw YouTubeDataApiException(
        'YouTube returned an unreadable response (${response.statusCode}).',
      );
    }

    final error = _asMap(decoded['error']);
    final message = error['message']?.toString().trim();
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw YouTubeDataApiException(
        message == null || message.isEmpty
            ? 'YouTube session expired. Reconnect your account.'
            : 'YouTube session expired: $message',
        requiresReconnect: true,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw YouTubeDataApiException(
        message == null || message.isEmpty
            ? 'YouTube request failed (${response.statusCode}).'
            : 'YouTube request failed: $message',
      );
    }
    final status = decoded['status']?.toString();
    if (status != null && status != 'STATUS_SUCCEEDED') {
      throw YouTubeDataApiException('YouTube refused the change ($status).');
    }
    if (message != null && message.isNotEmpty) {
      throw YouTubeDataApiException('YouTube request failed: $message');
    }
    return decoded;
  }

  Future<YouTubeSessionInfo?> resolveSession(String? cookie) async {
    final activeCookie = cookie ?? session?.cookie;
    if (activeCookie == null || !YouTubeCookieService.hasApiSid(activeCookie)) {
      return null;
    }

    final shell = await _getShell(activeCookie);
    final html = shell['html'] as String;
    final loggedIn = _loggedInConfig.firstMatch(html)?.group(1) == 'true';
    final clientVersion = _clientVersionConfig.firstMatch(html)?.group(1);
    final authUser =
        _sessionIndexConfig.firstMatch(html)?.group(1) ??
        YouTubeCookieService.authUserFromCookie(activeCookie);
    final pageId = _pageIdConfig.firstMatch(html)?.group(1);
    final dataSyncId = _dataSyncIdConfig.firstMatch(html)?.group(1);
    final visitorData = _visitorDataConfig.firstMatch(html)?.group(1);

    final hints = YouTubeSessionInfo(
      cookie: activeCookie,
      authUser: authUser,
      pageId: pageId,
      dataSyncId: dataSyncId,
      visitorData: visitorData,
      clientVersion: clientVersion,
      loggedIn: loggedIn,
    );
    if (!loggedIn) {
      return hints;
    }

    setSession(hints);
    return hints;
  }

  @override
  Future<List<YouTubePlaylistImport>> fetchMyPlaylists(String? token) async {
    final cards = <Map<String, dynamic>>[];
    final seenIds = <String>{};

    for (final browseId in _libraryBrowseIds) {
      String? continuation;
      var page = 0;

      do {
        final body = continuation == null
            ? {'browseId': browseId}
            : {'continuation': continuation};
        final response = await _post('browse', body, cookie: token);
        for (final card in _collect(response, 'gridPlaylistRenderer')) {
          final id = _playlistId(card['navigationEndpoint']);
          if (id.isEmpty || !seenIds.add(id)) continue;
          cards.add(card);
        }
        for (final card in _collect(response, 'musicTwoRowItemRenderer')) {
          final id = _playlistId(card['navigationEndpoint']);
          if (id.isEmpty || !seenIds.add(id)) continue;
          if (_runsText(card['title']).isEmpty) continue;
          cards.add(card);
        }
        continuation = _continuation(response);
      } while (continuation != null && page++ < 10);
    }

    final playlists = <YouTubePlaylistImport>[];
    for (final card in cards) {
      final id = _playlistId(card['navigationEndpoint']);
      final title = _runsText(card['title']);
      if (id.isEmpty || title.isEmpty) continue;
      final thumbnail = _thumbnail(card);
      final songs = await _fetchPlaylistSongs(id, cookie: token);
      final fingerprint = sha1
          .convert(
            utf8.encode(
              '$title|${songs.map((s) => s['remotePlaylistItemId'] ?? s['id']).join(',')}',
            ),
          )
          .toString();
      playlists.add(
        YouTubePlaylistImport(
          id: id,
          title: title,
          thumbnail: thumbnail,
          songs: songs,
          etag: fingerprint,
        ),
      );
    }
    return playlists;
  }

  Future<List<Map<String, dynamic>>> _fetchPlaylistSongs(
    String playlistId, {
    String? cookie,
  }) async {
    final songs = <Map<String, dynamic>>[];
    final seen = <String>{};
    String? continuation;
    var page = 0;

    do {
      final body = continuation == null
          ? {'browseId': 'VL${playlistId.replaceFirst(RegExp(r'^VL'), '')}'}
          : {'continuation': continuation};
      final response = await _post('browse', body, cookie: cookie);
      final shelf = _firstMap(response, 'musicPlaylistShelfRenderer');
      final items = shelf != null && shelf['contents'] is List
          ? shelf['contents'] as List
          : response.containsKey('onResponseReceivedActions')
          ? _collect(response, 'musicResponsiveListItemRenderer')
          : _collect(response, 'musicResponsiveListItemRenderer');
      for (final item in items) {
        final song = _parsePlaylistItem(item);
        if (song == null) continue;
        final key = '${song['remotePlaylistItemId']}|${song['id']}';
        if (!seen.add(key)) continue;
        songs.add(song);
      }
      continuation =
          _continuation(response) ??
          (shelf == null ? null : _continuation(shelf));
    } while (continuation != null && page++ < 20);

    return songs;
  }

  Map<String, dynamic>? _parsePlaylistItem(dynamic raw) {
    final data = _asMap(_asMap(raw)['musicResponsiveListItemRenderer']);
    if (data.isEmpty) return null;

    String? videoId = _asMap(data['playlistItemData'])['videoId']?.toString();
    String? setVideoId;
    for (final action in _collect(data, 'playlistEditEndpoint')) {
      for (final entry in (action['actions'] as List? ?? const [])) {
        final item = _asMap(entry);
        setVideoId ??= item['setVideoId']?.toString();
        videoId ??= item['removedVideoId']?.toString();
      }
    }
    videoId ??= _findString(data, 'videoId');
    if (videoId == null || videoId.isEmpty) return null;

    final title = _flexText(data, 0);
    if (title.isEmpty || title == 'Song deleted') return null;

    var artist = _flexText(data, 1);
    if (artist.isEmpty) {
      artist = _findString(data, 'videoOwnerChannelTitle') ?? '';
    }

    final durationText = _fixedText(data, 0);
    final duration = durationText.isEmpty
        ? 0
        : DurationUtils.parseDuration(durationText).inSeconds;

    final thumbnail = _thumbnail(data);
    final remoteItemId = setVideoId != null && setVideoId.isNotEmpty
        ? '$setVideoId|$videoId'
        : videoId;

    return {
      'id': videoId,
      'title': title,
      'artist': artist,
      'artists': [
        {'id': '', 'name': artist},
      ],
      'thumbnail': thumbnail,
      'duration': duration,
      'remotePlaylistItemId': remoteItemId,
    };
  }

  @override
  Future<String> createPlaylist({
    String? token,
    required String title,
    String description = '',
    String privacyStatus = 'private',
  }) async {
    final response = await _post('playlist/create', {
      'title': title,
      'description': description,
      'privacyStatus': privacyStatus == 'public' ? 'PUBLIC' : 'PRIVATE',
    }, cookie: token);
    final id =
        response['playlistId']?.toString() ??
        _findString(response, 'playlistId') ??
        '';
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
    await _editPlaylist(playlistId, [
      {'action': 'ACTION_SET_PLAYLIST_NAME', 'playlistName': title},
    ], cookie: token);
  }

  @override
  Future<void> deletePlaylist({
    String? token,
    required String playlistId,
  }) async {
    try {
      await _post('playlist/delete', {
        'playlistId': _rawPlaylistId(playlistId),
      }, cookie: token);
    } on YouTubeDataApiException catch (e) {
      if (e.message.contains('(404)')) return;
      rethrow;
    }
  }

  @override
  Future<String> addPlaylistItem({
    String? token,
    required String playlistId,
    required String videoId,
  }) async {
    final response = await _editPlaylist(playlistId, [
      {'action': 'ACTION_ADD_VIDEO', 'addedVideoId': videoId},
    ], cookie: token);
    final results = response['playlistEditResults'];
    if (results is List) {
      for (final entry in results) {
        final added = _asMap(_asMap(entry)['playlistEditVideoAddedResultData']);
        final addedVideoId = added['videoId']?.toString();
        final setVideoId = added['setVideoId']?.toString();
        if (addedVideoId != null && addedVideoId.isNotEmpty) {
          return setVideoId != null && setVideoId.isNotEmpty
              ? '$setVideoId|$addedVideoId'
              : addedVideoId;
        }
      }
    }
    return videoId;
  }

  @override
  Future<void> deletePlaylistItem({
    String? token,
    required String playlistId,
    required String playlistItemId,
  }) async {
    final parsed = _parseRemoteItemId(playlistItemId);
    final action = <String, dynamic>{
      'action': 'ACTION_REMOVE_VIDEO',
      'removedVideoId': parsed.videoId,
    };
    if (parsed.setVideoId.isNotEmpty) {
      action['setVideoId'] = parsed.setVideoId;
    }
    await _editPlaylist(playlistId, [action], cookie: token);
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
    final parsed = _parseRemoteItemId(playlistItemId);
    if (orderedRemoteItemIds != null && orderedRemoteItemIds.isNotEmpty) {
      await movePlaylistItems(
        token: token,
        playlistId: playlistId,
        orderedRemoteItemIds: orderedRemoteItemIds,
      );
      return;
    }

    final current = await _fetchPlaylistEntries(playlistId, cookie: token);
    final target = parsed.setVideoId.isNotEmpty
        ? parsed.setVideoId
        : parsed.videoId;
    final desired = current.where((e) => e != target).toList();
    final index = position.clamp(0, desired.length);
    desired.insert(index, target);
    await _applyOrder(playlistId, current, desired, cookie: token);
  }

  @override
  Future<void> movePlaylistItems({
    String? token,
    required String playlistId,
    required List<String> orderedRemoteItemIds,
  }) async {
    final current = await _fetchPlaylistEntries(playlistId, cookie: token);
    final desired = <String>[];
    for (final id in orderedRemoteItemIds) {
      final parsed = _parseRemoteItemId(id);
      final entry = parsed.setVideoId.isNotEmpty
          ? parsed.setVideoId
          : parsed.videoId;
      if (current.contains(entry) && !desired.contains(entry)) {
        desired.add(entry);
      }
    }
    await _applyOrder(playlistId, current, desired, cookie: token);
  }

  Future<void> _applyOrder(
    String playlistId,
    List<String> current,
    List<String> desired, {
    String? cookie,
  }) async {
    if (desired.isEmpty) return;
    var working = List<String>.from(current);
    final actions = <Map<String, dynamic>>[];
    final moved = <String>{};

    for (var index = 0; index < desired.length; index++) {
      final target = desired[index];
      final successor = index + 1 < desired.length ? desired[index + 1] : null;
      final currentIndex = working.indexOf(target);
      final workingSuccessor =
          currentIndex >= 0 && currentIndex + 1 < working.length
          ? working[currentIndex + 1]
          : null;
      if (currentIndex == index ||
          (currentIndex == -1 && workingSuccessor == successor)) {
        continue;
      }
      if (!moved.add(target)) continue;
      if (currentIndex >= 0) working.removeAt(currentIndex);
      final insertIndex = working.indexOf(successor ?? '');
      if (insertIndex >= 0) {
        working.insert(insertIndex, target);
      } else {
        working.add(target);
      }
      final action = <String, dynamic>{
        'action': 'ACTION_MOVE_VIDEO_BEFORE',
        'setVideoId': target,
      };
      if (successor != null) {
        action['movedSetVideoIdSuccessor'] = successor;
      }
      actions.add(action);
    }

    if (actions.isEmpty) return;
    await _editPlaylist(playlistId, actions, cookie: cookie);
  }

  Future<List<String>> _fetchPlaylistEntries(
    String playlistId, {
    String? cookie,
  }) async {
    final songs = await _fetchPlaylistSongs(playlistId, cookie: cookie);
    final entries = <String>[];
    for (final song in songs) {
      final remoteId = song['remotePlaylistItemId']?.toString() ?? '';
      final parsed = _parseRemoteItemId(remoteId);
      final entry = parsed.setVideoId.isNotEmpty
          ? parsed.setVideoId
          : parsed.videoId;
      if (entry.isNotEmpty && !entries.contains(entry)) entries.add(entry);
    }
    return entries;
  }

  Future<Map<String, dynamic>> _editPlaylist(
    String playlistId,
    List<Map<String, dynamic>> actions, {
    String? cookie,
  }) async {
    if (actions.isEmpty) return const {};
    return _post('browse/edit_playlist', {
      'playlistId': _rawPlaylistId(playlistId),
      'actions': actions,
    }, cookie: cookie);
  }

  ({String setVideoId, String videoId}) _parseRemoteItemId(String raw) {
    final parts = raw.split('|');
    if (parts.length == 2) {
      return (setVideoId: parts[0], videoId: parts[1]);
    }
    return (setVideoId: '', videoId: raw);
  }

  String _rawPlaylistId(String id) => id.replaceFirst(RegExp(r'^VL'), '');

  String _playlistId(dynamic endpoint) {
    final browse = _asMap(_asMap(endpoint)['browseEndpoint']);
    final id = browse['browseId']?.toString() ?? '';
    if (id.startsWith('VL')) return id.substring(2);
    if (id.startsWith('PL') || id.startsWith('OLAK5uy') || id == 'LM') {
      return id;
    }
    return '';
  }

  String? _continuation(dynamic root) {
    for (final cont in _collect(root, 'nextContinuationData')) {
      final token = _asMap(cont)['continuation']?.toString();
      if (token != null && token.isNotEmpty) return token;
    }
    for (final renderer in _collect(root, 'continuationCommand')) {
      final token = _asMap(renderer)['token']?.toString();
      if (token != null && token.isNotEmpty) return token;
    }
    return null;
  }

  String _flexText(Map<String, dynamic> data, int index) {
    final columns = data['flexColumns'];
    if (columns is! List || index >= columns.length) return '';
    final renderer = _asMap(
      _asMap(columns[index])['musicResponsiveListItemFlexColumnRenderer'],
    );
    final text = _asMap(renderer['text']);
    return _runsText(text);
  }

  String _fixedText(Map<String, dynamic> data, int index) {
    final columns = data['fixedColumns'];
    if (columns is! List || index >= columns.length) return '';
    final renderer = _asMap(
      _asMap(columns[index])['musicResponsiveListItemFixedColumnRenderer'],
    );
    return _runsText(_asMap(renderer['text']));
  }

  String _runsText(dynamic text) {
    final data = _asMap(text);
    final runs = data['runs'];
    if (runs is List) {
      final buffer = StringBuffer();
      for (final run in runs) {
        buffer.write(_asMap(run)['text']?.toString() ?? '');
      }
      return buffer.toString().trim();
    }
    return data['simpleText']?.toString().trim() ?? '';
  }

  String _thumbnail(dynamic node) {
    final variants = <Map<String, dynamic>>[];
    void walk(dynamic current) {
      if (current is Map) {
        for (final entry in current.entries) {
          if (entry.key.toString() == 'thumbnails') {
            if (entry.value is List) {
              for (final variant in entry.value as List) {
                variants.add(_asMap(variant));
              }
            } else if (entry.value is Map) {
              variants.add(_asMap(entry.value));
            }
          } else {
            walk(entry.value);
          }
        }
      } else if (current is List) {
        for (final item in current) {
          walk(item);
        }
      }
    }

    walk(node);
    Map<String, dynamic>? best;
    for (final variant in variants) {
      final url = variant['url']?.toString() ?? '';
      if (url.isEmpty) continue;
      final width = (variant['width'] as num?)?.toInt() ?? 0;
      if (best == null || width > ((best['width'] as num?)?.toInt() ?? 0)) {
        best = variant;
      }
    }
    return best?['url']?.toString() ?? '';
  }

  String? _findString(dynamic root, String key) {
    if (root is Map) {
      for (final entry in root.entries) {
        if (entry.key.toString() == key && entry.value is String) {
          return entry.value as String;
        }
        final nested = _findString(entry.value, key);
        if (nested != null) return nested;
      }
    } else if (root is List) {
      for (final item in root) {
        final nested = _findString(item, key);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _collect(dynamic root, String key) {
    final found = <Map<String, dynamic>>[];
    void walk(dynamic node) {
      if (node is Map) {
        for (final entry in node.entries) {
          if (entry.key.toString() == key && entry.value is Map) {
            found.add(_asMap(entry.value));
          } else {
            walk(entry.value);
          }
        }
      } else if (node is List) {
        for (final item in node) {
          walk(item);
        }
      }
    }

    walk(root);
    return found;
  }

  Map<String, dynamic>? _firstMap(dynamic root, String key) {
    final matches = _collect(root, key);
    return matches.isEmpty ? null : matches.first;
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }

  @override
  void close() {
    if (_ownsClient) _client.close();
  }
}
