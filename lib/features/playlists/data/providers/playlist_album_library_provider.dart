import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';

import '../../../../core/services/spotify_playlist_service.dart';
import '../../../../core/services/spotify_track_matcher.dart';
import '../../../../core/services/youtube_data_api.dart';
import '../../../../core/services/youtube_sync_service.dart';

/// Live progress of a Spotify playlist being matched in the background.
class PlaylistImportProgress {
  final int total;
  int matched;
  bool done;

  PlaylistImportProgress({
    required this.total,
    this.matched = 0,
    this.done = false,
  });

  double get fraction => total <= 0 ? 0 : (matched / total).clamp(0.0, 1.0);
}

class PlaylistAlbumLibraryProvider with ChangeNotifier {
  static const String _playlistsBox = 'saved_playlists';
  static const String _albumsBox = 'saved_albums';
  static const String _createdBox = 'created_playlists';
  static const String _playlistSongsBox = 'playlist_songs';
  static const String _youtubeImportPrefix = 'youtube_import:';
  static const String _youtubeImportSource = 'youtube_data_api';

  Box<String> get _playlists => Hive.box<String>(_playlistsBox);
  Box<String> get _albums => Hive.box<String>(_albumsBox);
  Box<String> get _createdPlaylistsBox => Hive.box<String>(_createdBox);
  Box<String> get _playlistSongs => Hive.box<String>(_playlistSongsBox);

  List<Map<String, dynamic>> _savedPlaylists = [];
  List<Map<String, dynamic>> _savedAlbums = [];
  List<Map<String, dynamic>> _createdPlaylists = [];
  bool _hasLoadedCreatedPlaylists = false;

  final Map<String, PlaylistImportProgress> _importProgress = {};
  Future<void> _backgroundImportQueue = Future<void>.value();

  bool isPlaylistsLoading = false;
  bool isAlbumsLoading = false;
  bool isCreatedPlaylistsLoading = false;

  List<Map<String, dynamic>> get savedPlaylists => _savedPlaylists;
  List<Map<String, dynamic>> get importedYouTubePlaylists => _savedPlaylists
      .where((playlist) => playlist['source'] == _youtubeImportSource)
      .toList();
  List<Map<String, dynamic>> get savedAlbums => _savedAlbums;
  List<Map<String, dynamic>> get createdPlaylists => _createdPlaylists;
  List<Map<String, dynamic>> get importedSpotifyPlaylists => _createdPlaylists
      .where(
        (playlist) =>
            (playlist['spotifyPlaylistId']?.toString() ?? '').isNotEmpty,
      )
      .toList();
  bool get hasLoadedCreatedPlaylists => _hasLoadedCreatedPlaylists;

  Future<void> loadSavedPlaylists({bool notify = true}) async {
    if (notify) {
      isPlaylistsLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }

    try {
      final values = _playlists.values.cast<String>().toList();
      final newList = values
          .map((e) => json.decode(e) as Map<String, dynamic>)
          .toList();

      newList.sort((a, b) {
        final aTs = (a['saved_at'] as int?) ?? 0;
        final bTs = (b['saved_at'] as int?) ?? 0;
        return bTs.compareTo(aTs);
      });

      _savedPlaylists = newList;
    } catch (e) {
      debugPrint('Error loading saved playlists: $e');
      _savedPlaylists = [];
    } finally {
      if (notify) {
        isPlaylistsLoading = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
      }
    }
  }

  Future<void> loadSavedAlbums({bool notify = true}) async {
    if (notify) {
      isAlbumsLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }

    try {
      final values = _albums.values.cast<String>().toList();
      final newList = values
          .map((e) => json.decode(e) as Map<String, dynamic>)
          .toList();

      newList.sort((a, b) {
        final aTs = (a['saved_at'] as int?) ?? 0;
        final bTs = (b['saved_at'] as int?) ?? 0;
        return bTs.compareTo(aTs);
      });

      _savedAlbums = newList;
    } catch (e) {
      debugPrint('Error loading saved albums: $e');
      _savedAlbums = [];
    } finally {
      if (notify) {
        isAlbumsLoading = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
      }
    }
  }

  Future<void> loadCreatedPlaylists({bool notify = true}) async {
    if (notify) {
      isCreatedPlaylistsLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }

    try {
      final values = _createdPlaylistsBox.values.cast<String>().toList();
      final newList = values
          .map((e) => json.decode(e) as Map<String, dynamic>)
          .toList();

      newList.sort((a, b) {
        final aTs =
            DateTime.tryParse(a['created'] ?? '')?.millisecondsSinceEpoch ?? 0;
        final bTs =
            DateTime.tryParse(b['created'] ?? '')?.millisecondsSinceEpoch ?? 0;
        return bTs.compareTo(aTs);
      });

      _createdPlaylists = newList;
    } catch (e) {
      debugPrint('Error loading created playlists: $e');
      _createdPlaylists = [];
    } finally {
      _hasLoadedCreatedPlaylists = true;
      if (notify) {
        isCreatedPlaylistsLoading = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
      }
    }
  }

  Future<void> loadAll({bool notify = true}) async {
    if (notify) {
      isPlaylistsLoading = true;
      isAlbumsLoading = true;
      isCreatedPlaylistsLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }

    await Future.wait([
      loadSavedPlaylists(notify: false),
      loadSavedAlbums(notify: false),

      loadCreatedPlaylistsWithThumbnails(notify: false),
    ]);

    if (notify) {
      isPlaylistsLoading = false;
      isAlbumsLoading = false;
      isCreatedPlaylistsLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  Future<void> savePlaylist(Map<String, dynamic> playlist) async {
    final playlistId =
        (playlist['playlistId'] ??
                DateTime.now().millisecondsSinceEpoch.toString())
            .toString();
    final item = Map<String, dynamic>.from(playlist);
    item['saved_at'] = DateTime.now().millisecondsSinceEpoch;
    await _playlists.put(playlistId, json.encode(item));
    await loadSavedPlaylists(notify: true);
  }

  Future<void> saveAlbum(Map<String, dynamic> album) async {
    final albumId =
        (album['albumId'] ?? DateTime.now().millisecondsSinceEpoch.toString())
            .toString();
    final item = Map<String, dynamic>.from(album);
    item['saved_at'] = DateTime.now().millisecondsSinceEpoch;
    await _albums.put(albumId, json.encode(item));
    await loadSavedAlbums(notify: true);
  }

  Future<void> renameYouTubePlaylist(
    String localSongsKey,
    String newName,
  ) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final stored = _playlists.get(localSongsKey);
    if (stored == null) return;
    final item = json.decode(stored) as Map<String, dynamic>;
    final source = item['source'];
    final isImported = source == _youtubeImportSource;
    final isConflictCopy = source == 'youtube_data_api_conflict';
    final isDetachedLocal =
        source == 'local' && item['localSongsKey']?.toString() == localSongsKey;
    if (!isImported && !isConflictCopy && !isDetachedLocal) return;
    item['name'] = trimmed;
    item['title'] = trimmed;
    item['localUpdatedAt'] = DateTime.now().millisecondsSinceEpoch;
    if (isImported) item['syncState'] = 'dirty';
    await _playlists.put(localSongsKey, json.encode(item));
    await loadSavedPlaylists(notify: true);
    final remoteId = item['remotePlaylistId']?.toString();
    if (isImported && remoteId != null && remoteId.isNotEmpty) {
      unawaited(
        YouTubeSyncService.instance.pushPlaylistRename(remoteId, trimmed),
      );
    }
  }

  Future<void> deletePlaylist(String playlistId) async {
    String? remoteId;
    String? songsKey;
    final stored = _playlists.get(playlistId);
    if (stored != null) {
      try {
        final item = json.decode(stored) as Map<String, dynamic>;
        remoteId = item['remotePlaylistId']?.toString();
        songsKey = item['localSongsKey']?.toString();
      } catch (e) {
        debugPrint('Error reading saved playlist before delete: $e');
      }
    }
    final targetRemoteId = remoteId;
    if (targetRemoteId != null && targetRemoteId.isNotEmpty) {
      await YouTubeSyncService.instance.queuePlaylistDelete(targetRemoteId);
    }
    if (songsKey != null && songsKey.isNotEmpty) {
      await _playlistSongs.delete(songsKey);
    }
    await _playlists.delete(playlistId);
    await loadSavedPlaylists(notify: true);
    if (targetRemoteId != null && targetRemoteId.isNotEmpty) {
      unawaited(YouTubeSyncService.instance.pushPlaylistDelete(targetRemoteId));
    }
  }

  /// Replaces only the playlists imported from the connected YouTube account.
  ///
  /// Call after the complete remote read succeeds so a partial API failure
  /// never removes a previously imported playlist.
  Future<void> syncYouTubePlaylists(
    List<YouTubePlaylistImport> playlists,
  ) async {
    final currentIds = <String>{};
    final remotePlaylistIds = playlists.map((playlist) => playlist.id).toSet();
    final metadata = <String, String>{};
    final songs = <String, String>{};
    final savedAt = DateTime.now().millisecondsSinceEpoch;

    for (final playlist in playlists) {
      final createdKey = _createdPlaylistKeyForRemoteId(playlist.id);
      if (createdKey != null) {
        await _syncCreatedPlaylistFromYouTube(createdKey, playlist, savedAt);
        continue;
      }

      final localId = '$_youtubeImportPrefix${playlist.id}';
      currentIds.add(localId);
      final existing = _playlists.get(localId);
      if (existing != null) {
        final item = json.decode(existing) as Map<String, dynamic>;
        if (item['source'] == _youtubeImportSource &&
            item['syncState'] == 'dirty') {
          await _preserveConflictIfNeeded(playlist, localId, item);
          continue;
        }
      }
      metadata[localId] = json.encode({
        'name': playlist.title,
        'title': playlist.title,
        'lastSyncedTitle': playlist.title,
        'thumbnail': playlist.thumbnail,
        'playlistId': localId,
        'remotePlaylistId': playlist.id,
        'remoteEtag': playlist.etag,
        'localSongsKey': localId,
        'contentType': 'Playlist',
        'source': _youtubeImportSource,
        'remoteSnapshotFingerprint': _remoteSnapshotFingerprint(playlist),
        'saved_at': savedAt,
        'syncState': 'clean',
        'lastSyncedAt': savedAt,
      });
      songs[localId] = json.encode(
        playlist.songs
            .map((song) => {...song, 'localUpdatedAt': savedAt})
            .toList(),
      );
    }

    await _playlists.putAll(metadata);
    await _playlistSongs.putAll(songs);

    for (final key in _createdPlaylistsBox.keys.toList()) {
      if (key is! String) continue;
      final stored = _createdPlaylistsBox.get(key);
      if (stored == null) continue;
      final item = json.decode(stored) as Map<String, dynamic>;
      final remoteId = item['remotePlaylistId']?.toString();
      if (item['source'] != _youtubeImportSource ||
          remoteId == null ||
          remotePlaylistIds.contains(remoteId)) {
        continue;
      }
      if (item['syncState'] == 'clean') {
        await _createdPlaylistsBox.delete(key);
        await _playlistSongs.delete(key);
        continue;
      }
      item.remove('remotePlaylistId');
      item.remove('remoteEtag');
      item.remove('remoteSnapshotFingerprint');
      item.remove('lastConflictFingerprint');
      item['source'] = 'local';
      item['syncState'] = 'clean';
      await _createdPlaylistsBox.put(key, json.encode(item));
    }

    for (final key in _playlists.keys.toList()) {
      if (key is! String || currentIds.contains(key)) continue;
      final stored = _playlists.get(key);
      if (stored == null) continue;
      try {
        final item = json.decode(stored) as Map<String, dynamic>;
        if (item['source'] != _youtubeImportSource) continue;
        if (item['syncState'] == 'dirty') {
          item.remove('remotePlaylistId');
          item.remove('remoteEtag');
          item.remove('remoteSnapshotFingerprint');
          item.remove('lastConflictFingerprint');
          item['source'] = 'local';
          item['syncState'] = 'clean';
          await _playlists.put(key, json.encode(item));
          continue;
        }
        await _playlists.delete(key);
        final songsKey = item['localSongsKey']?.toString();
        if (songsKey != null && songsKey.isNotEmpty) {
          await _playlistSongs.delete(songsKey);
        }
      } catch (e) {
        debugPrint('Error removing stale YouTube playlist import: $e');
      }
    }

    await loadSavedPlaylists(notify: false);
    await loadCreatedPlaylistsWithThumbnails(notify: false);
    notifyListeners();
  }

  bool get hasDirtyRemotePlaylists =>
      dirtyImportedPlaylists.any(
        (playlist) =>
            (playlist['remotePlaylistId']?.toString() ?? '').isNotEmpty,
      ) ||
      dirtyCreatedPlaylists.any(
        (playlist) =>
            (playlist['remotePlaylistId']?.toString() ?? '').isNotEmpty,
      );

  Future<void> preserveYouTubeConflicts(
    List<YouTubePlaylistImport> remotePlaylists,
  ) async {
    final remoteById = {
      for (final playlist in remotePlaylists) playlist.id: playlist,
    };
    for (final playlist in dirtyImportedPlaylists) {
      final localKey = playlist['playlistId']?.toString();
      final remoteId = playlist['remotePlaylistId']?.toString();
      final remote = remoteById[remoteId];
      if (localKey == null || remote == null) continue;
      await _preserveConflictIfNeeded(remote, localKey, playlist);
    }
    for (final playlist in dirtyCreatedPlaylists) {
      final localKey = playlist['name']?.toString();
      final remoteId = playlist['remotePlaylistId']?.toString();
      final remote = remoteById[remoteId];
      if (localKey == null || remote == null) continue;
      await _preserveConflictIfNeeded(remote, localKey, playlist);
    }
  }

  Future<void> _preserveConflictIfNeeded(
    YouTubePlaylistImport remote,
    String localKey,
    Map<String, dynamic> local,
  ) async {
    final fingerprint = _remoteSnapshotFingerprint(remote);
    final previousFingerprint = local['remoteSnapshotFingerprint'];
    if (previousFingerprint == null ||
        fingerprint == previousFingerprint ||
        local['lastConflictFingerprint'] == fingerprint) {
      return;
    }
    await _saveYouTubeConflictCopy(remote, localKey);
    debugPrint(
      'Preserved a conflicting YouTube playlist snapshot for $localKey.',
    );
    final remoteItems = {
      for (final song in remote.songs)
        if ((song['remotePlaylistItemId']?.toString() ?? '').isNotEmpty)
          song['remotePlaylistItemId'].toString():
              (song['id'] ?? song['videoId'])?.toString(),
    };
    final localSongs = await getPlaylistSongs(localKey);
    var itemMappingsChanged = false;
    for (final song in localSongs) {
      final itemId = song['remotePlaylistItemId']?.toString();
      if (itemId == null || itemId.isEmpty) continue;
      final localVideoId = (song['id'] ?? song['videoId'])?.toString();
      if (remoteItems[itemId] == localVideoId) continue;
      song.remove('remotePlaylistItemId');
      song['localUpdatedAt'] = DateTime.now().millisecondsSinceEpoch;
      itemMappingsChanged = true;
    }
    if (itemMappingsChanged) {
      await _playlistSongs.put(localKey, json.encode(localSongs));
    }
    local['lastConflictFingerprint'] = fingerprint;
    final box = _createdPlaylistsBox.containsKey(localKey)
        ? _createdPlaylistsBox
        : _playlists;
    await box.put(localKey, json.encode(local));
  }

  String? _createdPlaylistKeyForRemoteId(String remotePlaylistId) {
    for (final key in _createdPlaylistsBox.keys) {
      if (key is! String) continue;
      final raw = _createdPlaylistsBox.get(key);
      if (raw == null) continue;
      final item = json.decode(raw) as Map<String, dynamic>;
      if (item['remotePlaylistId']?.toString() == remotePlaylistId) {
        return key;
      }
    }
    return null;
  }

  Future<void> _syncCreatedPlaylistFromYouTube(
    String localKey,
    YouTubePlaylistImport remote,
    int savedAt,
  ) async {
    final raw = _createdPlaylistsBox.get(localKey);
    if (raw == null) return;
    final item = json.decode(raw) as Map<String, dynamic>;
    if (item['syncState'] == 'dirty') {
      await _preserveConflictIfNeeded(remote, localKey, item);
      return;
    }

    final remoteName = remote.title;
    final nameCollision =
        (localKey != remoteName &&
            _createdPlaylistsBox.containsKey(remoteName)) ||
        (localKey != remoteName && _playlistSongs.containsKey(remoteName));
    if (nameCollision) {
      item['syncState'] = 'dirty';
      item['localUpdatedAt'] = savedAt;
      await _preserveConflictIfNeeded(remote, localKey, item);
      await _createdPlaylistsBox.put(localKey, json.encode(item));
      return;
    }

    if (localKey != remoteName) {
      final existingSongs = _playlistSongs.get(localKey);
      await _createdPlaylistsBox.delete(localKey);
      await _createdPlaylistsBox.put(remoteName, json.encode(item));
      if (existingSongs != null) {
        await _playlistSongs.delete(localKey);
        await _playlistSongs.put(remoteName, existingSongs);
      }
    }
    item['name'] = remoteName;
    item['title'] = remoteName;
    item['thumbnail'] = remote.thumbnail;
    item['remoteEtag'] = remote.etag;
    item['remoteSnapshotFingerprint'] = _remoteSnapshotFingerprint(remote);
    item['lastSyncedTitle'] = remoteName;
    item['syncState'] = 'clean';
    item['lastSyncedAt'] = savedAt;
    await _createdPlaylistsBox.put(remoteName, json.encode(item));
    await _playlistSongs.put(
      remoteName,
      json.encode(
        remote.songs
            .map((song) => {...song, 'localUpdatedAt': savedAt})
            .toList(),
      ),
    );
  }

  String _remoteSnapshotFingerprint(YouTubePlaylistImport playlist) =>
      _snapshotFingerprint(playlist.title, playlist.songs);

  String _snapshotFingerprint(String title, List<Map<String, dynamic>> songs) =>
      json.encode({
        'title': title,
        'items': songs
            .map(
              (song) => [
                song['remotePlaylistItemId']?.toString() ?? '',
                (song['id'] ?? song['videoId'])?.toString() ?? '',
              ],
            )
            .toList(),
      });

  Future<void> _saveYouTubeConflictCopy(
    YouTubePlaylistImport playlist,
    String remotePlaylistKey,
  ) async {
    final conflictKey =
        'youtube_conflict:${playlist.id}:${DateTime.now().microsecondsSinceEpoch}';
    final localUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    await _playlists.put(
      conflictKey,
      json.encode({
        'name': '${playlist.title} (Conflict)',
        'title': '${playlist.title} (Conflict)',
        'thumbnail': playlist.thumbnail,
        'playlistId': conflictKey,
        'localSongsKey': conflictKey,
        'contentType': 'Playlist',
        'source': 'youtube_data_api_conflict',
        'conflictOfPlaylistId': remotePlaylistKey,
        'saved_at': localUpdatedAt,
        'localUpdatedAt': localUpdatedAt,
        'syncState': 'clean',
      }),
    );
    await _playlistSongs.put(
      conflictKey,
      json.encode(
        playlist.songs
            .map((song) => {...song, 'localUpdatedAt': localUpdatedAt})
            .toList(),
      ),
    );
  }

  Future<void> deleteAlbum(String albumId) async {
    await _albums.delete(albumId);
    await loadSavedAlbums(notify: true);
  }

  Future<void> saveCreatedPlaylist(
    String name, {
    String? thumbnail,
    String? spotifyPlaylistId,
  }) async {
    final exists = _createdPlaylistsBox.values.cast<String>().any((e) {
      final item = json.decode(e) as Map<String, dynamic>;
      return item['name'] == name;
    });

    if (exists) {
      throw Exception('Playlist already exists');
    }

    final item = {
      'name': name,
      'created': DateTime.now().toIso8601String(),
      'thumbnail': thumbnail,
      'source': 'local',
      'syncState': 'dirty',
      'localUpdatedAt': DateTime.now().millisecondsSinceEpoch,
      if (spotifyPlaylistId != null && spotifyPlaylistId.isNotEmpty)
        'spotifyPlaylistId': spotifyPlaylistId,
    };

    await _createdPlaylistsBox.put(name, json.encode(item));
    await loadCreatedPlaylists(notify: true);
    unawaited(
      YouTubeSyncService.instance.pushPlaylistCreate(this, localName: name),
    );
  }

  /// Saves a playlist under [desiredName], appending " (2)", " (3)"… if a
  /// playlist with that name already exists, and returns the name used.
  Future<String> createPlaylistWithUniqueName(
    String desiredName, {
    String? thumbnail,
    String? spotifyPlaylistId,
  }) async {
    var candidate = desiredName;
    var index = 2;
    while (true) {
      try {
        await saveCreatedPlaylist(
          candidate,
          thumbnail: thumbnail,
          spotifyPlaylistId: spotifyPlaylistId,
        );
        return candidate;
      } catch (_) {
        candidate = '$desiredName ($index)';
        index++;
      }
    }
  }

  /// Live progress of a background import for [playlistName], or null.
  PlaylistImportProgress? getImportProgress(String playlistName) =>
      _importProgress[playlistName];

  bool isImportingPlaylist(String playlistName) {
    final progress = _importProgress[playlistName];
    return progress != null && !progress.done;
  }

  /// Matches [tracks] to YouTube Music and appends them to [playlistName] as
  /// they are found, so the playlist can be opened while this runs.
  Future<void> importSpotifyTracksIntoPlaylist(
    String playlistName,
    List<SpotifyTrack> tracks, {
    required int totalTracks,
    int alreadyMatched = 0,
    SpotifyTrackMatcherApi? matcher,
  }) async {
    if (tracks.isEmpty) return;

    final progress = PlaylistImportProgress(
      total: totalTracks,
      matched: alreadyMatched,
    );
    _importProgress[playlistName] = progress;
    notifyListeners();

    final operation = _backgroundImportQueue.then((_) async {
      try {
        await (matcher ?? SpotifyTrackMatcher()).matchAll(
          tracks,
          onMatched: (song) async {
            await saveSongToPlaylist(playlistName, song);
            progress.matched++;
            notifyListeners();
          },
        );
      } catch (e) {
        debugPrint('Background Spotify import failed for $playlistName: $e');
      } finally {
        progress.done = true;
        notifyListeners();
      }
    });
    _backgroundImportQueue = operation.catchError((_) {});
    return operation;
  }

  Future<void> removeSongsFromImportedPlaylist(
    String playlistName,
    Set<String> songIds,
  ) async {
    if (songIds.isEmpty) return;
    final existingJson = _playlistSongs.get(playlistName);
    if (existingJson == null) return;
    final songs = (json.decode(existingJson) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final remotePlaylistId = _remoteIdForPlaylistKey(playlistName);
    final removed = <Map<String, dynamic>>[];
    final kept = <Map<String, dynamic>>[];
    for (final song in songs) {
      final id = (song['id'] ?? song['videoId'] ?? '').toString();
      if (id.isNotEmpty && songIds.contains(id)) {
        removed.add(song);
      } else {
        kept.add(song);
      }
    }
    if (removed.isEmpty) return;

    await _markDirty(playlistName);
    if (remotePlaylistId != null && remotePlaylistId.isNotEmpty) {
      for (final song in removed) {
        final itemId = song['remotePlaylistItemId']?.toString();
        if (itemId != null && itemId.isNotEmpty) {
          await YouTubeSyncService.instance.queueItemDelete(
            itemId,
            playlistId: remotePlaylistId,
          );
        }
      }
    }
    await _playlistSongs.put(playlistName, json.encode(kept));
    try {
      final thumb = await getTopSongThumbnail(playlistName);
      await _applyThumbnail(playlistName, thumb);
    } catch (e) {
      debugPrint('Error updating thumbnail after sync removal: $e');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });
    if (remotePlaylistId != null && remotePlaylistId.isNotEmpty) {
      for (final song in removed) {
        final itemId = song['remotePlaylistItemId']?.toString();
        if (itemId != null && itemId.isNotEmpty) {
          unawaited(
            YouTubeSyncService.instance.pushRemoveSong(
              itemId,
              playlistId: remotePlaylistId,
            ),
          );
        }
      }
    }
  }

  Future<void> _markDirty(String key, {bool orderChanged = false}) async {
    for (final box in [_createdPlaylistsBox, _playlists]) {
      final raw = box.get(key);
      if (raw == null) continue;
      final item = json.decode(raw) as Map<String, dynamic>;
      item['syncState'] = 'dirty';
      item['localUpdatedAt'] = DateTime.now().millisecondsSinceEpoch;
      if (orderChanged) item['orderDirty'] = true;
      await box.put(key, json.encode(item));
      await loadSavedPlaylists(notify: false);
      await loadCreatedPlaylistsWithThumbnails(notify: false);
      return;
    }
  }

  String? _remoteIdForPlaylistKey(String key) {
    final created = _createdPlaylistsBox.get(key);
    if (created != null) {
      try {
        final item = json.decode(created) as Map<String, dynamic>;
        return item['remotePlaylistId']?.toString();
      } catch (_) {}
    }
    final saved = _playlists.get(key);
    if (saved != null) {
      try {
        final item = json.decode(saved) as Map<String, dynamic>;
        return item['remotePlaylistId']?.toString();
      } catch (_) {}
    }
    return null;
  }

  List<Map<String, dynamic>> get dirtyCreatedPlaylists =>
      _createdPlaylists.where((p) => p['syncState'] == 'dirty').toList();

  List<Map<String, dynamic>> get dirtyImportedPlaylists => _savedPlaylists
      .where(
        (p) => p['source'] == _youtubeImportSource && p['syncState'] == 'dirty',
      )
      .toList();

  String? remotePlaylistIdForKey(String localKey) =>
      _remoteIdForPlaylistKey(localKey);

  Future<void> markPlaylistRemoteId(
    String localKey,
    String remotePlaylistId,
  ) async {
    final createdRaw = _createdPlaylistsBox.get(localKey);
    final box = createdRaw != null ? _createdPlaylistsBox : _playlists;
    final raw = createdRaw ?? _playlists.get(localKey);
    if (raw == null) return;
    final item = json.decode(raw) as Map<String, dynamic>;
    item['remotePlaylistId'] = remotePlaylistId;
    item['source'] = _youtubeImportSource;
    item['lastSyncedTitle'] = item['name'];
    item['syncState'] = 'dirty';
    await box.put(localKey, json.encode(item));
    await loadSavedPlaylists(notify: false);
    await loadCreatedPlaylistsWithThumbnails(notify: true);
  }

  Future<void> markPlaylistClean(
    String localKey, {
    Object? syncedLocalUpdatedAt,
  }) async {
    for (final box in [_createdPlaylistsBox, _playlists]) {
      final raw = box.get(localKey);
      if (raw == null) continue;
      final item = json.decode(raw) as Map<String, dynamic>;
      if (syncedLocalUpdatedAt != null &&
          item['localUpdatedAt'] != syncedLocalUpdatedAt) {
        return;
      }
      item['syncState'] = 'clean';
      item['lastSyncedTitle'] = item['name'] ?? item['title'];
      item.remove('lastConflictFingerprint');
      item.remove('orderDirty');
      item['lastSyncedAt'] = DateTime.now().millisecondsSinceEpoch;
      final remoteId = item['remotePlaylistId']?.toString();
      if (remoteId != null &&
          remoteId.isNotEmpty &&
          item['source'] == _youtubeImportSource) {
        final title =
            item['name']?.toString() ?? item['title']?.toString() ?? '';
        item['remoteSnapshotFingerprint'] = _snapshotFingerprint(
          title,
          await getPlaylistSongs(localKey),
        );
      }
      await box.put(localKey, json.encode(item));
      await loadSavedPlaylists(notify: false);
      await loadCreatedPlaylistsWithThumbnails(notify: true);
      return;
    }
  }

  Future<void> attachRemotePlaylistItemId(
    String playlistName,
    String videoId,
    String itemId,
  ) async {
    final latest = await getPlaylistSongs(playlistName);
    for (final song in latest) {
      if ((song['id'] ?? song['videoId'])?.toString() == videoId &&
          (song['remotePlaylistItemId'] == null ||
              song['remotePlaylistItemId'].toString().isEmpty)) {
        song['remotePlaylistItemId'] = itemId;
        break;
      }
    }
    await _playlistSongs.put(playlistName, json.encode(latest));
  }

  Future<void> markPlaylistSynced(
    String localName, {
    required String remotePlaylistId,
    List<Map<String, dynamic>>? songs,
  }) async {
    final raw = _createdPlaylistsBox.get(localName);
    if (raw == null) return;
    final item = json.decode(raw) as Map<String, dynamic>;
    item['remotePlaylistId'] = remotePlaylistId;
    item['source'] = 'youtube_data_api';
    item['syncState'] = 'clean';
    item['lastSyncedAt'] = DateTime.now().millisecondsSinceEpoch;
    await _createdPlaylistsBox.put(localName, json.encode(item));
    if (songs != null) {
      for (final song in songs) {
        final itemId = song['remotePlaylistItemId']?.toString();
        final videoId = (song['id'] ?? song['videoId'])?.toString();
        if (itemId == null || itemId.isEmpty || videoId == null) continue;
        await attachRemotePlaylistItemId(localName, videoId, itemId);
      }
    }
    await loadCreatedPlaylistsWithThumbnails(notify: true);
  }

  Future<void> deleteCreatedPlaylist(String name) async {
    final remoteId = _remoteIdForPlaylistKey(name);
    if (remoteId != null && remoteId.isNotEmpty) {
      await YouTubeSyncService.instance.queuePlaylistDelete(remoteId);
    }
    await _createdPlaylistsBox.delete(name);
    await _playlistSongs.delete(name);
    await loadCreatedPlaylists(notify: true);
    if (remoteId != null && remoteId.isNotEmpty) {
      unawaited(YouTubeSyncService.instance.pushPlaylistDelete(remoteId));
    }
  }

  /// Renames a created playlist, moving both its metadata and its songs to
  /// the new key so nothing is orphaned. Throws when the target name is
  /// already taken.
  Future<void> renameCreatedPlaylist(String oldName, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed == oldName) return;

    final collision =
        _createdPlaylistsBox.containsKey(trimmed) ||
        _playlistSongs.containsKey(trimmed);
    if (collision) {
      throw Exception('A playlist named "$trimmed" already exists');
    }

    final createdJson = _createdPlaylistsBox.get(oldName);
    final songsJson = _playlistSongs.get(oldName);
    String? remoteId;

    if (createdJson != null) {
      final item = json.decode(createdJson) as Map<String, dynamic>;
      item['name'] = trimmed;
      item['localUpdatedAt'] = DateTime.now().millisecondsSinceEpoch;
      item['syncState'] = 'dirty';
      remoteId = item['remotePlaylistId']?.toString();
      await _createdPlaylistsBox.delete(oldName);
      await _createdPlaylistsBox.put(trimmed, json.encode(item));
    }
    if (songsJson != null) {
      await _playlistSongs.delete(oldName);
      await _playlistSongs.put(trimmed, songsJson);
    }

    await loadCreatedPlaylistsWithThumbnails(notify: true);
    if (remoteId != null && remoteId.isNotEmpty) {
      unawaited(
        YouTubeSyncService.instance.pushPlaylistRename(remoteId, trimmed),
      );
    }
  }

  /// Sets the playlist cover to the picture of the song at the top of the
  /// playlist.
  Future<void> setCoverFromTopSong(String playlistName) async {
    final thumbnail = await getTopSongThumbnail(playlistName);
    await _applyThumbnail(playlistName, thumbnail);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });
  }

  Future<void> saveSongToPlaylist(
    String playlistName,
    Map<String, dynamic> song,
  ) async {
    final existingJson = _playlistSongs.get(playlistName);
    List<dynamic> songs = [];
    if (existingJson != null) {
      try {
        songs = json.decode(existingJson) as List<dynamic>;
      } catch (_) {
        songs = [];
      }
    }
    final songMap = Map<String, dynamic>.from(song);
    songMap['localUpdatedAt'] = DateTime.now().millisecondsSinceEpoch;
    songs.add(songMap);
    await _playlistSongs.put(playlistName, json.encode(songs));
    await _markDirty(playlistName);

    try {
      // The cover follows the top song of the playlist.
      final newThumb = await getTopSongThumbnail(playlistName);
      await _applyThumbnail(playlistName, newThumb);
    } catch (e) {
      debugPrint(
        'Error updating created playlist thumbnail for $playlistName: $e',
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    final remotePlaylistId = _remoteIdForPlaylistKey(playlistName);
    final videoId = (songMap['id'] ?? songMap['videoId'])?.toString();
    if (remotePlaylistId != null &&
        remotePlaylistId.isNotEmpty &&
        videoId != null &&
        videoId.isNotEmpty) {
      unawaited(() async {
        final itemId = await YouTubeSyncService.instance.pushAddSong(
          remotePlaylistId: remotePlaylistId,
          videoId: videoId,
        );
        if (itemId == null || itemId.isEmpty) return;
        final latest = await getPlaylistSongs(playlistName);
        for (var i = latest.length - 1; i >= 0; i--) {
          if (latest[i]['id']?.toString() == videoId &&
              (latest[i]['remotePlaylistItemId'] == null ||
                  latest[i]['remotePlaylistItemId'].toString().isEmpty)) {
            latest[i]['remotePlaylistItemId'] = itemId;
            break;
          }
        }
        await _playlistSongs.put(playlistName, json.encode(latest));
      }());
    }
  }

  Future<void> removeSongFromPlaylist(
    String playlistName,
    String songId,
  ) async {
    final existingJson = _playlistSongs.get(playlistName);
    if (existingJson == null) return;
    try {
      final songs = (json.decode(existingJson) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final removed = songs
          .where((s) => s['id'].toString() == songId.toString())
          .toList();
      final remotePlaylistId = _remoteIdForPlaylistKey(playlistName);
      await _markDirty(playlistName);
      if (remotePlaylistId != null && remotePlaylistId.isNotEmpty) {
        for (final song in removed) {
          final itemId = song['remotePlaylistItemId']?.toString();
          if (itemId != null && itemId.isNotEmpty) {
            await YouTubeSyncService.instance.queueItemDelete(
              itemId,
              playlistId: remotePlaylistId,
            );
          }
        }
      }
      songs.removeWhere((s) => s['id'].toString() == songId.toString());
      await _playlistSongs.put(playlistName, json.encode(songs));

      try {
        final latestThumb = await getTopSongThumbnail(playlistName);
        await _applyThumbnail(playlistName, latestThumb);
      } catch (e) {
        debugPrint(
          'Error updating thumbnail after removal for $playlistName: $e',
        );
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });

      if (remotePlaylistId != null && remotePlaylistId.isNotEmpty) {
        for (final s in removed) {
          final itemId = s['remotePlaylistItemId']?.toString();
          if (itemId != null && itemId.isNotEmpty) {
            unawaited(
              YouTubeSyncService.instance.pushRemoveSong(
                itemId,
                playlistId: remotePlaylistId,
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Error removing song from $playlistName: $e');
    }
  }

  /// Writes [thumbnail] (or removes the key when null) to the created
  /// playlist's stored metadata and its in-memory entry.
  Future<void> _applyThumbnail(String playlistName, String? thumbnail) async {
    final createdJson = _createdPlaylistsBox.get(playlistName);
    if (createdJson == null) return;

    final createdItem = json.decode(createdJson) as Map<String, dynamic>;
    if (thumbnail != null && thumbnail.isNotEmpty) {
      createdItem['thumbnail'] = thumbnail;
    } else {
      createdItem.remove('thumbnail');
    }
    await _createdPlaylistsBox.put(playlistName, json.encode(createdItem));

    final idx = _createdPlaylists.indexWhere((p) => p['name'] == playlistName);
    if (idx != -1) {
      if (thumbnail != null && thumbnail.isNotEmpty) {
        _createdPlaylists[idx]['thumbnail'] = thumbnail;
      } else {
        _createdPlaylists[idx].remove('thumbnail');
      }
    }
  }

  Future<void> reorderPlaylistSongs(
    String playlistName,
    int oldIndex,
    int newIndex,
  ) async {
    final existingJson = _playlistSongs.get(playlistName);
    if (existingJson == null) return;
    try {
      final songs = (json.decode(existingJson) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .toList();
      if (oldIndex < 0 ||
          newIndex < 0 ||
          oldIndex >= songs.length ||
          newIndex > songs.length) {
        return;
      }
      if (oldIndex == newIndex) return;
      final item = songs.removeAt(oldIndex);
      final insertIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
      songs.insert(insertIndex, item);
      item['localUpdatedAt'] = DateTime.now().millisecondsSinceEpoch;
      await _playlistSongs.put(playlistName, json.encode(songs));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });

      final remotePlaylistId = _remoteIdForPlaylistKey(playlistName);
      final remoteItemId = item['remotePlaylistItemId']?.toString();
      final videoId = (item['id'] ?? item['videoId'])?.toString();
      await _markDirty(playlistName, orderChanged: true);
      if (remotePlaylistId != null && remotePlaylistId.isNotEmpty) {
        if (remoteItemId != null &&
            remoteItemId.isNotEmpty &&
            videoId != null &&
            videoId.isNotEmpty) {
          unawaited(
            YouTubeSyncService.instance.pushMoveSong(
              remotePlaylistId: remotePlaylistId,
              remotePlaylistItemId: remoteItemId,
              videoId: videoId,
              position: insertIndex,
              orderedRemoteItemIds: songs
                  .map((s) => s['remotePlaylistItemId']?.toString() ?? '')
                  .where((s) => s.isNotEmpty)
                  .toList(),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error reordering songs in $playlistName: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPlaylistSongs(
    String playlistName,
  ) async {
    final existingJson = _playlistSongs.get(playlistName);
    if (existingJson == null) return [];
    try {
      final list = (json.decode(existingJson) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      return list;
    } catch (e) {
      debugPrint('Error decoding songs for $playlistName: $e');
      return [];
    }
  }

  Future<int> getSongCountForPlaylist(String playlistName) async {
    final songs = await getPlaylistSongs(playlistName);
    return songs.length;
  }

  /// The cover is the picture of the song at the top of the playlist.
  Future<String?> getTopSongThumbnail(String playlistName) async {
    final songs = await getPlaylistSongs(playlistName);
    if (songs.isEmpty) return null;

    final thumbnail = songs.first['thumbnail']?.toString();
    return (thumbnail == null || thumbnail.isEmpty) ? null : thumbnail;
  }

  /// Kept for callers written against the old name. The cover now tracks the
  /// top song rather than the most recently added one.
  Future<String?> getLatestSongThumbnail(String playlistName) =>
      getTopSongThumbnail(playlistName);

  Future<void> loadCreatedPlaylistsWithThumbnails({bool notify = true}) async {
    if (notify) {
      isCreatedPlaylistsLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }

    try {
      final values = _createdPlaylistsBox.values.cast<String>().toList();
      final newList = values
          .map((e) => json.decode(e) as Map<String, dynamic>)
          .toList();

      newList.sort((a, b) {
        final aTs =
            DateTime.tryParse(a['created'] ?? '')?.millisecondsSinceEpoch ?? 0;
        final bTs =
            DateTime.tryParse(b['created'] ?? '')?.millisecondsSinceEpoch ?? 0;
        return bTs.compareTo(aTs);
      });

      for (var playlist in newList) {
        final latestThumbnail = await getLatestSongThumbnail(playlist['name']);
        if (latestThumbnail != null) {
          playlist['thumbnail'] = latestThumbnail;
        }
      }

      _createdPlaylists = newList;
    } catch (e) {
      debugPrint('Error loading created playlists: $e');
      _createdPlaylists = [];
    } finally {
      _hasLoadedCreatedPlaylists = true;
      if (notify) {
        isCreatedPlaylistsLoading = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
      }
    }
  }
}
