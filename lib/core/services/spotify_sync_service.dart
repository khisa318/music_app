import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../features/playlists/data/providers/playlist_album_library_provider.dart';
import 'settings_storage_service.dart';
import 'spotify_auth_service.dart';
import 'spotify_playlist_import_service.dart';
import 'spotify_playlist_service.dart';
import 'spotify_track_matcher.dart';

abstract class SpotifySyncAuth {
  Future<SpotifyAuthTokens?> tokens();
}

abstract class SpotifySyncLibrary {
  Future<List<SpotifyPlaylist>> getCurrentUserPlaylists({
    required String accessToken,
    required String clientToken,
  });

  Future<SpotifyPlaylist> getLikedSongs({
    required String accessToken,
    required String clientToken,
  });

  Future<SpotifyPlaylist> getAuthenticatedPlaylist({
    required String playlistId,
    required String accessToken,
    required String clientToken,
  });
}

class SpotifySyncService {
  SpotifySyncService._()
      : _auth = SpotifyAuthService.instance,
        _spotify = SpotifyPlaylistService(),
        _importer = const SpotifyPlaylistImportService(),
        _matcher = null;

  static final SpotifySyncService instance = SpotifySyncService._();

  SpotifySyncService.forTesting({
    SpotifySyncAuth? auth,
    SpotifySyncLibrary? spotify,
    SpotifyPlaylistImportService? importer,
    SpotifyTrackMatcherApi? matcher,
  })  : _auth = auth ?? SpotifyAuthService.instance,
        _spotify = spotify ?? SpotifyPlaylistService(),
        _importer = importer ?? const SpotifyPlaylistImportService(),
        _matcher = matcher ?? _DummyTrackMatcher();

  static const _stateKey = 'spotify_sync_state';
  static const int _autoImportForegroundCount = 3;
  static const int _autoUpdateForegroundCount = 5;

  final SpotifySyncAuth _auth;
  final SpotifySyncLibrary _spotify;
  final SpotifyPlaylistImportService _importer;
  final SpotifyTrackMatcherApi? _matcher;

  Future<void> _syncQueue = Future<void>.value();

  Future<void> sync(
    PlaylistAlbumLibraryProvider library, {
    bool interactive = false,
  }) {
    final operation = _syncQueue.then((_) => _sync(library));
    _syncQueue = operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('Spotify auto-sync failed: $error');
    });
    if (interactive) return operation;
    return operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('Spotify auto-sync suppressed: $error');
    });
  }

  Future<Map<String, dynamic>> _readState() async {
    final box = await SettingsStorageService.getBox();
    final raw = box.get(_stateKey);
    if (raw == null) return <String, dynamic>{'playlists': <String, dynamic>{}};
    try {
      final decoded = json.decode(raw as String) as Map<String, dynamic>;
      final playlists = decoded['playlists'];
      if (playlists is! Map) {
        return <String, dynamic>{'playlists': <String, dynamic>{}};
      }
      return {
        'playlists': playlists.map(
          (key, value) => MapEntry(
            key.toString(),
            value is Map
                ? value.map((k, v) => MapEntry(k.toString(), v))
                : <String, dynamic>{},
          ),
        ),
      };
    } catch (_) {
      return <String, dynamic>{'playlists': <String, dynamic>{}};
    }
  }

  Future<void> _writeState(Map<String, dynamic> state) async {
    final box = await SettingsStorageService.getBox();
    await box.put(_stateKey, json.encode(state));
  }

  Future<void> _sync(PlaylistAlbumLibraryProvider library) async {
    final tokens = await _auth.tokens();
    if (tokens == null) return;

    final summaries = await _spotify.getCurrentUserPlaylists(
      accessToken: tokens.accessToken,
      clientToken: tokens.clientToken,
    );
    final remote = <SpotifyPlaylist>[
      const SpotifyPlaylist(
        id: 'liked-songs',
        name: 'Spotify Liked Songs',
        owner: 'Spotify',
        thumbnail: 'https://misc.scdn.co/liked-songs/liked-songs-640.png',
        tracks: [],
      ),
    ];
    final seen = <String>{'liked-songs'};
    for (final playlist in summaries) {
      if (playlist.id.isEmpty || !seen.add(playlist.id)) continue;
      remote.add(playlist);
    }

    final state = await _readState();
    final mappings = state['playlists'] as Map<String, dynamic>;
    final remoteIds = remote.map((p) => p.id).toSet();

    for (final summary in remote) {
      final full = await _fetchFull(
        summary,
        tokens.accessToken,
        tokens.clientToken,
      );
      if (full == null) continue;
      final playlist = summary.id == 'liked-songs'
          ? full.copyWith(name: 'Spotify Liked Songs')
          : full.copyWith(
              name: summary.name.isNotEmpty ? summary.name : full.name,
              thumbnail: summary.thumbnail ?? full.thumbnail,
            );
      final fingerprint = _fingerprint(playlist);
      final existing = mappings[playlist.id];

      if (existing == null || existing['deleted'] == true) {
        if (existing?['deleted'] == true) continue;
        final result = await _importer.importPlaylist(
          playlist,
          library,
          foregroundCount: _autoImportForegroundCount,
          matcher: _matcher,
        );
        mappings[playlist.id] = {
          'localName': result.playlistName,
          'fingerprint': fingerprint,
        };
        continue;
      }

      final storedName = existing['localName']?.toString() ?? '';
      final local = library.createdPlaylists.firstWhere(
        (p) => p['spotifyPlaylistId']?.toString() == playlist.id,
        orElse: () => library.createdPlaylists
            .where((p) => storedName.isNotEmpty && p['name'] == storedName)
            .firstOrNull
            ?? const <String, dynamic>{},
      );
      final localName = local['name']?.toString() ?? '';
      if (localName.isEmpty) {
        existing['deleted'] = true;
        continue;
      }
      existing['localName'] = localName;
      existing.remove('deleted');
      if (existing['fingerprint'] == fingerprint) continue;

      await _syncChanges(playlist, localName, library);
      existing['fingerprint'] = fingerprint;
    }

    for (final key in mappings.keys.toList()) {
      if (remoteIds.contains(key)) continue;
      final mapping = mappings[key] as Map<String, dynamic>?;
      if (mapping == null || mapping['deleted'] == true) continue;
      final localName = mapping['localName']?.toString() ?? '';
      final local = library.createdPlaylists
          .where((p) => p['name'] == localName)
          .firstOrNull;
      if (local != null && local['spotifyPlaylistId']?.toString() == key) {
        if (local['syncState'] != 'dirty') {
          await library.deleteCreatedPlaylist(localName);
        }
      }
      mappings.remove(key);
    }

    state['syncedAt'] = DateTime.now().toIso8601String();
    await _writeState(state);
  }

  Future<SpotifyPlaylist?> _fetchFull(
    SpotifyPlaylist summary,
    String accessToken,
    String clientToken,
  ) async {
    try {
      return summary.id == 'liked-songs'
          ? await _spotify.getLikedSongs(
              accessToken: accessToken,
              clientToken: clientToken,
            )
          : await _spotify.getAuthenticatedPlaylist(
              playlistId: summary.id,
              accessToken: accessToken,
              clientToken: clientToken,
            );
    } on SpotifyImportException catch (e) {
      debugPrint('Spotify sync skipped "${summary.name}": $e');
      return null;
    }
  }

  Future<void> _syncChanges(
    SpotifyPlaylist playlist,
    String localName,
    PlaylistAlbumLibraryProvider library,
  ) async {
    final remoteIds = <String>{
      for (final track in playlist.tracks)
        if (track.spotifyId != null && track.spotifyId!.isNotEmpty)
          track.spotifyId!,
    };
    final localSongs = await library.getPlaylistSongs(localName);
    final localById = <String, Map<String, dynamic>>{};
    var allHaveSpotifyId = localSongs.isNotEmpty;
    for (final song in localSongs) {
      final spotifyId = song['spotifyId']?.toString() ?? '';
      if (spotifyId.isEmpty) {
        allHaveSpotifyId = false;
        continue;
      }
      localById[spotifyId] = song;
    }
    if (!allHaveSpotifyId) return;

    final removedVideoIds = <String>{};
    for (final entry in localById.entries) {
      if (!remoteIds.contains(entry.key)) {
        final videoId = (entry.value['id'] ?? entry.value['videoId'])?.toString();
        if (videoId != null && videoId.isNotEmpty) {
          removedVideoIds.add(videoId);
        }
      }
    }
    if (removedVideoIds.isNotEmpty) {
      await library.removeSongsFromImportedPlaylist(
        localName,
        removedVideoIds,
      );
    }

    final added = playlist.tracks
        .where(
          (track) =>
              track.spotifyId != null &&
              track.spotifyId!.isNotEmpty &&
              !localById.containsKey(track.spotifyId),
        )
        .toList();
    if (added.isEmpty) return;

    final matcher = _matcher ?? SpotifyTrackMatcher();
    final foreground = added.take(_autoUpdateForegroundCount).toList();
    final background = added.skip(_autoUpdateForegroundCount).toList();

    await matcher.matchAll(
      foreground,
      onMatched: (song) async {
        await library.saveSongToPlaylist(localName, song);
      },
    );
    if (background.isNotEmpty) {
      unawaited(
        library.importSpotifyTracksIntoPlaylist(
          localName,
          background,
          totalTracks: background.length,
          matcher: matcher,
        ),
      );
    }
  }

  static String _fingerprint(SpotifyPlaylist playlist) {
    final bytes = utf8.encode(
      '${playlist.name}|${playlist.tracks.map((t) => t.spotifyId ?? '${t.title}|${t.artists}').join(',')}',
    );
    return sha1.convert(bytes).toString();
  }
}

class _DummyTrackMatcher implements SpotifyTrackMatcherApi {
  @override
  Future<List<Map<String, dynamic>>> matchAll(
    List<SpotifyTrack> tracks, {
    int concurrency = 3,
    FutureOr<void> Function(Map<String, dynamic> song)? onMatched,
    void Function(int completed, int total)? onProgress,
  }) async {
    final matched = <Map<String, dynamic>>[];
    for (final track in tracks) {
      final song = <String, dynamic>{
        'id': track.spotifyId ?? track.title,
        'title': track.title,
        'artist': track.artists,
        'duration': track.durationMs ~/ 1000,
        if (track.spotifyId != null) 'spotifyId': track.spotifyId,
      };
      matched.add(song);
      if (onMatched != null) await onMatched(song);
    }
    onProgress?.call(tracks.length, tracks.length);
    return matched;
  }
}
