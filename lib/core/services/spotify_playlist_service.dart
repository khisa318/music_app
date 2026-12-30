import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'spotify_sync_service.dart';

/// A single track read from a public Spotify playlist.
class SpotifyTrack {
  final String title;
  final String artists;
  final int durationMs;
  final String? spotifyId;

  const SpotifyTrack({
    required this.title,
    required this.artists,
    required this.durationMs,
    this.spotifyId,
  });

  /// The first credited artist, used as the primary search term.
  String get primaryArtist {
    if (artists.isEmpty) return '';
    return artists.split(',').first.trim();
  }
}

/// Playlist metadata plus its full track list.
class SpotifyPlaylist {
  final String id;
  final String name;
  final String owner;
  final String? thumbnail;
  final List<SpotifyTrack> tracks;
  final int? trackCount;

  const SpotifyPlaylist({
    required this.id,
    required this.name,
    required this.owner,
    required this.thumbnail,
    required this.tracks,
    this.trackCount,
  });

  SpotifyPlaylist copyWith({
    String? id,
    String? name,
    String? owner,
    String? thumbnail,
    List<SpotifyTrack>? tracks,
    int? trackCount,
  }) {
    return SpotifyPlaylist(
      id: id ?? this.id,
      name: name ?? this.name,
      owner: owner ?? this.owner,
      thumbnail: thumbnail ?? this.thumbnail,
      tracks: tracks ?? this.tracks,
      trackCount: trackCount ?? this.trackCount,
    );
  }
}

/// The reason a Spotify playlist could not be loaded.
enum SpotifyImportError { notFound, unauthorized, forbidden, network, parse }

class SpotifyImportException implements Exception {
  final SpotifyImportError type;
  final String? details;

  const SpotifyImportException(this.type, {this.details});

  @override
  String toString() => 'SpotifyImportException($type, $details)';
}

/// Reads public Spotify playlists without authentication by scraping the
/// JSON embedded in the playlist's embed page.
class SpotifyPlaylistService implements SpotifySyncLibrary {
  SpotifyPlaylistService({Dio? dio}) : _dio = dio ?? _defaultDio();

  final Dio _dio;
  static const _graphqlUrl =
      'https://api-partner.spotify.com/pathfinder/v2/query';
  static const _libraryQueryHash =
      '973e511ca44261fda7eebac8b653155e7caee3675abb4fb110cc1b8c78b091c3';
  static const _playlistQueryHash =
      '346811f856fb0b7e4f6c59f8ebea78dd081c6e2fb01b77c954b26259d5fc6763';
  static const _likedSongsQueryHash =
      '087278b20b743578a6262c2b0b4bcd20d879c503cc359a2285baf083ef944240';
  static const _webPlayerUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      followRedirects: true,
      responseType: ResponseType.plain,
      headers: const {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
      },
    ),
  );

  /// Matches every supported Spotify playlist link and returns its id.
  ///
  /// Accepts `open.spotify.com/playlist/{id}` (including `intl-xx/` locale
  /// prefixes and query strings such as `?si=`) and `spotify:playlist:{id}`.
  /// Returns `null` when [url] is not a valid playlist link.
  static String? extractPlaylistId(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;

    // Spotify URI: spotify:playlist:{id}
    final uriMatch = RegExp(
      r'^spotify:playlist:([a-zA-Z0-9]{22})',
    ).firstMatch(trimmed);
    if (uriMatch != null) return uriMatch.group(1);

    // Web link, tolerating a locale path segment and query parameters. The
    // match is intentionally lenient at the end so links pasted with trailing
    // share text still resolve.
    final webMatch = RegExp(
      r'^(?:https?://)?(?:open|play)\.spotify\.com/(?:intl-[a-zA-Z-]+/)?playlist/([a-zA-Z0-9]{22})',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (webMatch != null) return webMatch.group(1);

    return null;
  }

  /// Fetches and parses the playlist. Throws [SpotifyImportException] with a
  /// typed reason so callers can show a specific message.
  Future<SpotifyPlaylist> getPlaylist(String playlistId) async {
    final Response<String> response;
    try {
      response = await _dio.get<String>(
        'https://open.spotify.com/embed/playlist/$playlistId',
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 404 || status == 410) {
        throw const SpotifyImportException(SpotifyImportError.notFound);
      }
      throw SpotifyImportException(
        SpotifyImportError.network,
        details: e.message,
      );
    }

    final html = response.data ?? '';
    final scriptMatch = RegExp(
      r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);

    if (scriptMatch == null) {
      throw const SpotifyImportException(SpotifyImportError.parse);
    }

    Map<String, dynamic> decoded;
    try {
      decoded = json.decode(scriptMatch.group(1)!) as Map<String, dynamic>;
    } catch (e) {
      throw SpotifyImportException(SpotifyImportError.parse, details: '$e');
    }

    // Missing or private playlists return an HTTP 200 page whose embedded
    // payload carries a 404 status.
    final pageProps = decoded['props']?['pageProps'];
    if (pageProps is Map) {
      final status = pageProps['status'];
      if (status is num && status >= 400) {
        throw const SpotifyImportException(SpotifyImportError.notFound);
      }
    }

    final entity = _findEntity(decoded);
    if (entity == null) {
      throw const SpotifyImportException(SpotifyImportError.parse);
    }

    final tracks = _parseTracks(entity['trackList']);

    if (tracks.isEmpty) {
      throw const SpotifyImportException(SpotifyImportError.notFound);
    }

    final name =
        _asString(entity['name']) ??
        _asString(entity['title']) ??
        'Spotify Playlist';

    return SpotifyPlaylist(
      id: playlistId,
      name: name,
      owner: _asString(entity['subtitle']) ?? 'Spotify',
      thumbnail: _parseCoverArt(entity['coverArt']),
      tracks: tracks,
      trackCount: tracks.length,
    );
  }

  @override
  Future<List<SpotifyPlaylist>> getCurrentUserPlaylists({
    required String accessToken,
    required String clientToken,
  }) async {
    final playlists = <SpotifyPlaylist>[];
    var offset = 0;

    while (true) {
      final page = await _postGraphql(
        operation: 'libraryV3',
        hash: _libraryQueryHash,
        accessToken: accessToken,
        clientToken: clientToken,
        variables: {
          'filters': ['Playlists'],
          'order': null,
          'textFilter': '',
          'features': [
            'LIKED_SONGS',
            'YOUR_EPISODES_V2',
            'PRERELEASES',
            'EVENTS',
          ],
          'limit': 50,
          'offset': offset,
          'flatten': true,
          'expandedFolders': <Object>[],
          'folderUri': null,
          'includeFoldersWhenFlattening': false,
        },
      );
      final library = _map(_map(_map(page['data'])?['me'])?['libraryV3']);
      if (library == null) {
        throw const SpotifyImportException(SpotifyImportError.parse);
      }
      final items = _list(library['items']) ?? const <dynamic>[];
      for (final item in items) {
        final wrapper = _map(_map(item)?['item']);
        if (wrapper == null ||
            !(_asString(
                  wrapper['__typename'],
                )?.toLowerCase().contains('playlist') ??
                false)) {
          continue;
        }
        final data = _map(wrapper['data']);
        final uri = _asString(wrapper['_uri']);
        final name = _asString(data?['name']);
        if (data == null ||
            data['__typename'] != 'Playlist' ||
            uri == null ||
            name == null) {
          continue;
        }
        final images = data['images'];
        playlists.add(
          SpotifyPlaylist(
            id: uri.substring(uri.lastIndexOf(':') + 1),
            name: name,
            owner:
                _asString(_map(_map(data['ownerV2'])?['data'])?['name']) ??
                'Spotify',
            thumbnail: _largestImage(images),
            tracks: const [],
            trackCount: null,
          ),
        );
      }

      final total = library['totalCount'];
      offset += items.length;
      if (items.isEmpty || total is! num || offset >= total) break;
    }

    return playlists;
  }

  @override
  Future<SpotifyPlaylist> getAuthenticatedPlaylist({
    required String playlistId,
    required String accessToken,
    required String clientToken,
  }) async {
    final tracks = <SpotifyTrack>[];
    var offset = 0;
    var name = 'Spotify Playlist';
    var owner = 'Spotify';
    String? thumbnail;
    int? total;

    while (true) {
      final page = await _postGraphql(
        operation: 'fetchPlaylist',
        hash: _playlistQueryHash,
        accessToken: accessToken,
        clientToken: clientToken,
        variables: {
          'uri': 'spotify:playlist:$playlistId',
          'offset': offset,
          'limit': 100,
          'enableWatchFeedEntrypoint': false,
        },
      );
      final playlist = _map(_map(page['data'])?['playlistV2']);
      final content = _map(playlist?['content']);
      if (playlist == null || content == null) {
        throw const SpotifyImportException(SpotifyImportError.parse);
      }

      if (offset == 0) {
        name = _asString(playlist['name']) ?? name;
        owner =
            _asString(_map(_map(playlist['ownerV2'])?['data'])?['name']) ??
            owner;
        thumbnail = _largestImage(playlist['images']);
      }
      final items = _list(content['items']) ?? const <dynamic>[];
      for (final item in items) {
        final track = _playlistTrack(item);
        if (track != null) tracks.add(track);
      }
      total = content['totalCount'] is num
          ? (content['totalCount'] as num).toInt()
          : null;
      offset += items.length;
      if (items.isEmpty || total == null || offset >= total) break;
    }

    return SpotifyPlaylist(
      id: playlistId,
      name: name,
      owner: owner,
      thumbnail: thumbnail,
      tracks: tracks,
      trackCount: total,
    );
  }

  @override
  Future<SpotifyPlaylist> getLikedSongs({
    required String accessToken,
    required String clientToken,
  }) async {
    final result = <SpotifyTrack>[];
    var offset = 0;
    int? total;
    while (true) {
      final page = await _postGraphql(
        operation: 'fetchLibraryTracks',
        hash: _likedSongsQueryHash,
        accessToken: accessToken,
        clientToken: clientToken,
        variables: {'offset': offset, 'limit': 100},
      );
      final tracks = _map(_map(_map(page['data'])?['me'])?['library']);
      if (tracks == null) {
        throw const SpotifyImportException(SpotifyImportError.parse);
      }
      final trackCollection = _map(tracks['tracks']);
      final items = _list(trackCollection?['items']) ?? const <dynamic>[];
      for (final item in items) {
        final track = _likedTrack(item);
        if (track != null) result.add(track);
      }
      total = trackCollection?['totalCount'] is num
          ? (trackCollection!['totalCount'] as num).toInt()
          : null;
      offset += items.length;
      if (items.isEmpty || total == null || offset >= total) break;
    }

    return SpotifyPlaylist(
      id: 'liked-songs',
      name: 'Liked Songs',
      owner: 'Spotify',
      thumbnail: 'https://misc.scdn.co/liked-songs/liked-songs-640.png',
      tracks: result,
      trackCount: total ?? result.length,
    );
  }

  Future<Map<String, dynamic>> _postGraphql({
    required String operation,
    required String hash,
    required String accessToken,
    required String clientToken,
    required Map<String, dynamic> variables,
  }) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await _dio.post<dynamic>(
          _graphqlUrl,
          data: {
            'variables': variables,
            'operationName': operation,
            'extensions': {
              'persistedQuery': {'version': 1, 'sha256Hash': hash},
            },
          },
          options: Options(
            responseType: ResponseType.json,
            contentType: 'application/json',
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Client-Token': clientToken,
              'Accept': 'application/json',
              'app-platform': 'WebPlayer',
              'Origin': 'https://open.spotify.com',
              'Referer': 'https://open.spotify.com/',
              'User-Agent': _webPlayerUserAgent,
            },
          ),
        );
        final data = response.data;
        if (data is! Map) {
          throw const SpotifyImportException(SpotifyImportError.parse);
        }
        final root = Map<String, dynamic>.from(data);
        final errors = _list(root['errors']);
        if (errors != null && errors.isNotEmpty) {
          final firstError = _map(errors.first);
          throw SpotifyImportException(
            SpotifyImportError.network,
            details:
                _asString(firstError?['message']) ??
                'Spotify rejected the library request.',
          );
        }
        return root;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (attempt < 2 && (status == null || status == 429 || status >= 500)) {
          await Future<void>.delayed(
            Duration(milliseconds: 400 * (attempt + 1)),
          );
          continue;
        }
        final type = switch (status) {
          401 => SpotifyImportError.unauthorized,
          403 => SpotifyImportError.forbidden,
          404 => SpotifyImportError.notFound,
          _ => SpotifyImportError.network,
        };
        throw SpotifyImportException(
          type,
          details: status == null
              ? e.message
              : 'Spotify library request failed (HTTP $status).',
        );
      }
    }
    throw const SpotifyImportException(SpotifyImportError.network);
  }

  static SpotifyTrack? _playlistTrack(dynamic item) {
    final wrapper = _map(item);
    final itemV2 = _map(wrapper?['itemV2']);
    final trackWrapper = _map(wrapper?['track']);
    final data =
        _map(itemV2?['data']) ??
        _map(trackWrapper?['data']) ??
        _map(wrapper?['data']);
    return _webPlayerTrack(data, 'duration');
  }

  static SpotifyTrack? _likedTrack(dynamic item) {
    final track = _map(_map(item)?['track']);
    final data = _map(track?['data']);
    if (data == null) return null;
    return _webPlayerTrack({
      ...data,
      if (data['uri'] == null && track?['_uri'] != null) 'uri': track?['_uri'],
    }, 'trackDuration');
  }

  static SpotifyTrack? _webPlayerTrack(dynamic value, String durationKey) {
    final data = _map(value);
    final title =
        _asString(data?['name']) ??
        _asString(data?['title']) ??
        _asString(_map(data?['track'])?['name']);
    final uri = _asString(data?['uri']) ?? _asString(data?['_uri']);
    if (data == null || title == null) return null;

    var artists = '';
    final artistGroups = <dynamic>[
      data['artists'],
      data['artistsV2'],
      data['firstArtist'],
    ];
    for (final artistGroup in artistGroups) {
      final map = _map(artistGroup);
      final items =
          _list(map?['items']) ?? (artistGroup is List ? artistGroup : null);
      if (items != null) {
        artists = items
            .map((artist) {
              final artistMap = _map(artist);
              final profile = _map(artistMap?['profile']);
              return _asString(profile?['name']) ??
                  _asString(artistMap?['name']) ??
                  _asString(artist);
            })
            .whereType<String>()
            .join(', ');
        if (artists.isNotEmpty) break;
      } else {
        final name = _asString(map?['name']);
        if (name != null) {
          artists = name;
          break;
        }
      }
    }
    final duration = _map(data[durationKey]) ?? _map(data['duration']);
    final durationMs = duration?['totalMilliseconds'];
    return SpotifyTrack(
      spotifyId: uri?.substring(uri.lastIndexOf(':') + 1),
      title: title,
      artists: artists,
      durationMs: durationMs is num ? durationMs.toInt() : 0,
    );
  }

  static String? _largestImage(dynamic imageData) {
    final imageMap = _map(imageData);
    final imageItems = _list(imageMap?['items']);
    final firstImage = imageItems == null || imageItems.isEmpty
        ? null
        : _map(imageItems.first);
    final sources = _list(firstImage?['sources']);
    if (sources == null || sources.isEmpty) return null;
    final sorted = sources.whereType<Map>().toList()
      ..sort((left, right) {
        final leftWidth = _map(left)?['width'];
        final rightWidth = _map(right)?['width'];
        return (rightWidth is num ? rightWidth.toInt() : 0).compareTo(
          leftWidth is num ? leftWidth.toInt() : 0,
        );
      });
    return _asString(_map(sorted.first)?['url']);
  }

  static Map<String, dynamic>? _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : null;

  static List<dynamic>? _list(dynamic value) => value is List ? value : null;

  /// Walks the JSON for the object that holds the track list.
  static Map<String, dynamic>? _findEntity(Map<String, dynamic> root) {
    // Preferred, versioned path.
    final direct = root['props']?['pageProps']?['state']?['data']?['entity'];
    if (direct is Map && direct['trackList'] is List) {
      return Map<String, dynamic>.from(direct);
    }

    // Fallback: search anywhere in the tree.
    return _searchForTrackList(root);
  }

  static Map<String, dynamic>? _searchForTrackList(dynamic node) {
    if (node is Map) {
      final list = node['trackList'];
      if (list is List && list.isNotEmpty) {
        return Map<String, dynamic>.from(node.map((k, v) => MapEntry('$k', v)));
      }
      for (final value in node.values) {
        final found = _searchForTrackList(value);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final value in node) {
        final found = _searchForTrackList(value);
        if (found != null) return found;
      }
    }
    return null;
  }

  static List<SpotifyTrack> _parseTracks(dynamic trackList) {
    final tracks = <SpotifyTrack>[];
    if (trackList is! List) return tracks;

    for (final item in trackList) {
      if (item is! Map) continue;

      final entityType = _asString(item['entityType']);
      if (entityType != null && entityType != 'track') continue;

      final title = _asString(item['title']);
      if (title == null || title.isEmpty) continue;

      final durationRaw = item['duration'];
      final durationMs = durationRaw is num ? durationRaw.toInt() : 0;

      tracks.add(
        SpotifyTrack(
          title: title,
          artists: _asString(item['subtitle']) ?? '',
          durationMs: durationMs,
        ),
      );
    }
    return tracks;
  }

  static String? _parseCoverArt(dynamic coverArt) {
    if (coverArt is! Map) return null;
    final sources = coverArt['sources'];
    if (sources is! List || sources.isEmpty) return null;
    final first = sources.first;
    if (first is Map) return _asString(first['url']);
    return null;
  }

  static String? _asString(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
}
