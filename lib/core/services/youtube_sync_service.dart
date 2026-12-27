import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'google_auth_config.dart';
import 'settings_storage_service.dart';
import 'youtube_data_api.dart';
import '../../features/playlists/data/providers/playlist_album_library_provider.dart';

class YouTubeSyncService {
  YouTubeSyncService._() : _api = YouTubeDataApi();

  @visibleForTesting
  YouTubeSyncService.forTesting(this._api);

  static final YouTubeSyncService instance = YouTubeSyncService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final YouTubeDataApi _api;
  Future<void>? _initialization;
  Future<void> _syncStateUpdates = Future<void>.value();
  Future<void> _syncQueue = Future<void>.value();
  String? connectedEmail;

  Future<void> initialize() {
    return _initialization ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    try {
      await _googleSignIn.initialize(
        serverClientId: GoogleAuthConfig.initializationServerClientId,
      );
      final box = await SettingsStorageService.getBox();
      connectedEmail = box.get('youtube_connected_email') as String?;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> markConnected(String? email) async {
    final box = await SettingsStorageService.getBox();
    connectedEmail = email;
    if (email == null) {
      await box.delete('youtube_connected_email');
    } else {
      await box.put('youtube_connected_email', email);
    }
  }

  Future<bool> get isConnected async {
    final box = await SettingsStorageService.getBox();
    return box.get('youtube_connected_email') != null;
  }

  static String describeAuthError(Object error) {
    if (error is YouTubeDataApiException) return error.message;
    if (error is GoogleSignInException) {
      switch (error.code) {
        case GoogleSignInExceptionCode.canceled:
          return 'Google sign-in was canceled.';
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          final detail = error.description?.trim();
          final suffix = detail == null || detail.isEmpty
              ? ''
              : ' Details: $detail';
          return 'Google Sign-In is not configured for this build. Add '
              'android/app/google-services.json with a web OAuth client, or '
              'rebuild with --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>.'
              '$suffix';
        case GoogleSignInExceptionCode.unknownError:
        default:
          final detail = error.description?.trim();
          return detail == null || detail.isEmpty
              ? 'Google sign-in failed. Check your Google/YouTube setup and try again.'
              : 'Google sign-in failed: $detail';
      }
    }
    return 'Could not connect to YouTube: $error';
  }

  Future<GoogleSignInAccount?> restoreAccount() async {
    await initialize();
    return _googleSignIn.attemptLightweightAuthentication();
  }

  Future<GoogleSignInAccount> authenticateInteractive() async {
    await initialize();
    return _googleSignIn.authenticate(
      scopeHint: const [YouTubeDataApi.playlistScope],
    );
  }

  Future<String> accessTokenForSync(GoogleSignInAccount account) async {
    final authorization =
        await account.authorizationClient.authorizationForScopes(const [
          YouTubeDataApi.playlistScope,
        ]) ??
        await account.authorizationClient.authorizeScopes(const [
          YouTubeDataApi.playlistScope,
        ]);
    await markConnected(account.email);
    return authorization.accessToken;
  }

  Future<({GoogleSignInAccount account, String accessToken})>
  connectInteractive() async {
    final account = await authenticateInteractive();
    final token = await accessTokenForSync(account);
    return (account: account, accessToken: token);
  }

  Future<String?> _getAccessToken({bool interactive = false}) async {
    await initialize();
    GoogleSignInAccount? account = await restoreAccount();
    if (account == null) {
      if (!interactive) return null;
      account = await authenticateInteractive();
    }
    if (interactive) return accessTokenForSync(account);
    final authorization = await account.authorizationClient
        .authorizationForScopes(const [YouTubeDataApi.playlistScope]);
    if (authorization == null) return null;
    await markConnected(account.email);
    return authorization.accessToken;
  }

  static const String _syncStateKey = 'youtube_sync_state';

  Future<Map<String, dynamic>> _readSyncState() async {
    final box = await SettingsStorageService.getBox();
    final raw = box.get(_syncStateKey);
    if (raw == null) return <String, dynamic>{};
    final decoded = json.decode(raw);
    if (decoded is! Map) {
      throw const FormatException('YouTube sync state must be a JSON object.');
    }
    return decoded.map((k, v) => MapEntry(k.toString(), v));
  }

  Future<void> _writeSyncState(Map<String, dynamic> state) async {
    final box = await SettingsStorageService.getBox();
    await box.put(_syncStateKey, json.encode(state));
  }

  Future<T> _updateSyncState<T>(T Function(Map<String, dynamic> state) update) {
    final previous = _syncStateUpdates;
    final completer = Completer<void>();
    _syncStateUpdates = completer.future;
    return () async {
      await previous;
      try {
        final state = await _readSyncState();
        final result = update(state);
        await _writeSyncState(state);
        return result;
      } finally {
        completer.complete();
      }
    }();
  }

  List<String> _readDeleteQueue(Map<String, dynamic> state, String key) {
    final value = state[key];
    if (value == null) return <String>[];
    if (value is! List) {
      throw FormatException('YouTube sync queue "$key" must be a list.');
    }
    return value.map((entry) => entry.toString()).toList();
  }

  Future<void> queuePlaylistDelete(String remotePlaylistId) async {
    await _updateSyncState((state) {
      final queue = _readDeleteQueue(state, 'deletedPlaylists');
      if (!queue.contains(remotePlaylistId)) queue.add(remotePlaylistId);
      state['deletedPlaylists'] = queue;
    });
  }

  Future<void> queueItemDelete(String remotePlaylistItemId) async {
    await _updateSyncState((state) {
      final queue = _readDeleteQueue(state, 'deletedItems');
      if (!queue.contains(remotePlaylistItemId)) {
        queue.add(remotePlaylistItemId);
      }
      state['deletedItems'] = queue;
    });
  }

  Future<void> _clearQueuedDelete({
    required String key,
    required String id,
  }) async {
    await _updateSyncState((state) {
      final queue = _readDeleteQueue(state, key);
      if (!queue.remove(id)) return;
      state[key] = queue;
    });
  }

  Future<({Set<String> playlists, Set<String> items})> _flushPendingDeletes(
    String token,
  ) async {
    final state = await _readSyncState();
    final playlistIds = _readDeleteQueue(state, 'deletedPlaylists');
    final failedPlaylists = <String>{};
    for (final id in playlistIds) {
      try {
        await _api.deletePlaylist(accessToken: token, playlistId: id);
        await _clearQueuedDelete(key: 'deletedPlaylists', id: id);
      } catch (e) {
        failedPlaylists.add(id);
        debugPrint('YouTube queued playlist delete failed: $e');
      }
    }
    final itemIds = _readDeleteQueue(state, 'deletedItems');
    final failedItems = <String>{};
    for (final id in itemIds) {
      try {
        await _api.deletePlaylistItem(accessToken: token, playlistItemId: id);
        await _clearQueuedDelete(key: 'deletedItems', id: id);
      } catch (e) {
        failedItems.add(id);
        debugPrint('YouTube queued item delete failed: $e');
      }
    }
    return (playlists: failedPlaylists, items: failedItems);
  }

  Future<void> syncFromYouTube(
    PlaylistAlbumLibraryProvider library, {
    bool interactive = false,
    String? accessToken,
  }) {
    final operation = _syncQueue.then(
      (_) => _syncFromYouTube(
        library,
        interactive: interactive,
        accessToken: accessToken,
      ),
    );
    _syncQueue = operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('Queued YouTube sync failed: $error');
    });
    return operation;
  }

  Future<void> _syncFromYouTube(
    PlaylistAlbumLibraryProvider library, {
    required bool interactive,
    required String? accessToken,
  }) async {
    try {
      final token =
          accessToken ?? await _getAccessToken(interactive: interactive);
      if (token == null) return;
      if (library.hasDirtyRemotePlaylists) {
        final remotePlaylists = await _api.fetchMyPlaylists(token);
        await library.preserveYouTubeConflicts(remotePlaylists);
      }
      await pushPendingLocalChanges(library, token: token);
      final pendingDeletes = await _readSyncState();
      final pendingPlaylistIds = _readDeleteQueue(
        pendingDeletes,
        'deletedPlaylists',
      ).toSet();
      final playlists = (await _api.fetchMyPlaylists(
        token,
      )).where((playlist) => !pendingPlaylistIds.contains(playlist.id));
      await library.syncYouTubePlaylists(playlists.toList());
      final box = await SettingsStorageService.getBox();
      await box.put('youtube_last_sync_at', DateTime.now().toIso8601String());
    } catch (e) {
      debugPrint('YouTube auto-sync failed: $e');
      if (interactive) rethrow;
    }
  }

  Future<void> pushPendingLocalChanges(
    PlaylistAlbumLibraryProvider library, {
    String? token,
  }) async {
    final accessToken = token ?? await _getAccessToken();
    if (accessToken == null) return;
    final failedDeletes = await _flushPendingDeletes(accessToken);

    for (final item in library.dirtyCreatedPlaylists) {
      final name = item['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      final remoteId = item['remotePlaylistId']?.toString();
      if (remoteId == null || remoteId.isEmpty) {
        await pushPlaylistCreate(
          library,
          localName: name,
          accessToken: accessToken,
          keepDirty: failedDeletes.items.isNotEmpty,
        );
      } else {
        try {
          await _pushDirtyPlaylist(
            library,
            item,
            name,
            remoteId,
            accessToken,
            keepDirty: failedDeletes.items.isNotEmpty,
          );
        } catch (e) {
          debugPrint('YouTube local playlist sync failed: $e');
        }
      }
    }

    for (final item in library.dirtyImportedPlaylists) {
      final localKey = item['playlistId']?.toString() ?? '';
      final remoteId = item['remotePlaylistId']?.toString();
      if (localKey.isEmpty || remoteId == null || remoteId.isEmpty) continue;
      try {
        await _pushDirtyPlaylist(
          library,
          item,
          localKey,
          remoteId,
          accessToken,
          keepDirty: failedDeletes.items.isNotEmpty,
        );
      } catch (e) {
        debugPrint('YouTube imported playlist sync failed: $e');
      }
    }
  }

  Future<void> _pushDirtyPlaylist(
    PlaylistAlbumLibraryProvider library,
    Map<String, dynamic> item,
    String localKey,
    String remotePlaylistId,
    String token, {
    bool keepDirty = false,
  }) async {
    final title = item['name']?.toString() ?? '';
    if (title.isNotEmpty && title != item['lastSyncedTitle']) {
      await _api.updatePlaylist(
        accessToken: token,
        playlistId: remotePlaylistId,
        title: title,
      );
    }

    var songs = await library.getPlaylistSongs(localKey);
    for (final song in songs) {
      final existingItemId = song['remotePlaylistItemId']?.toString();
      if (existingItemId != null && existingItemId.isNotEmpty) continue;
      final videoId = (song['id'] ?? song['videoId'])?.toString();
      if (videoId == null || videoId.isEmpty) continue;
      final itemId = await _api.addPlaylistItem(
        accessToken: token,
        playlistId: remotePlaylistId,
        videoId: videoId,
      );
      if (itemId.isEmpty) {
        throw const YouTubeDataApiException(
          'YouTube did not return a playlist item id.',
        );
      }
      await library.attachRemotePlaylistItemId(localKey, videoId, itemId);
    }

    if (item['orderDirty'] == true) {
      songs = await library.getPlaylistSongs(localKey);
      for (var position = 0; position < songs.length; position++) {
        final song = songs[position];
        final itemId = song['remotePlaylistItemId']?.toString();
        final videoId = (song['id'] ?? song['videoId'])?.toString();
        if (itemId == null ||
            itemId.isEmpty ||
            videoId == null ||
            videoId.isEmpty) {
          continue;
        }
        await _api.movePlaylistItem(
          accessToken: token,
          playlistItemId: itemId,
          playlistId: remotePlaylistId,
          videoId: videoId,
          position: position,
        );
      }
    }
    if (!keepDirty) {
      await library.markPlaylistClean(
        localKey,
        syncedLocalUpdatedAt: item['localUpdatedAt'],
      );
    }
  }

  Future<void> pushPlaylistCreate(
    PlaylistAlbumLibraryProvider library, {
    required String localName,
    String? accessToken,
    bool keepDirty = false,
  }) async {
    try {
      final token = accessToken ?? await _getAccessToken();
      if (token == null) return;
      var remoteId = library.remotePlaylistIdForKey(localName);
      if (remoteId == null || remoteId.isEmpty) {
        remoteId = await _api.createPlaylist(
          accessToken: token,
          title: localName,
        );
        await library.markPlaylistRemoteId(localName, remoteId);
      }
      final item = library.dirtyCreatedPlaylists.firstWhere(
        (playlist) => playlist['name'] == localName,
        orElse: () => {'name': localName, 'remotePlaylistId': remoteId},
      );
      await _pushDirtyPlaylist(
        library,
        item,
        localName,
        remoteId,
        token,
        keepDirty: keepDirty,
      );
    } catch (e) {
      debugPrint('YouTube push create failed: $e');
    }
  }

  Future<void> pushPlaylistRename(String remotePlaylistId, String title) async {
    try {
      final token = await _getAccessToken();
      if (token == null) return;
      await _api.updatePlaylist(
        accessToken: token,
        playlistId: remotePlaylistId,
        title: title,
      );
    } catch (e) {
      debugPrint('YouTube push rename failed: $e');
    }
  }

  Future<void> pushPlaylistDelete(String remotePlaylistId) async {
    try {
      final token = await _getAccessToken();
      if (token == null) return;
      await _api.deletePlaylist(
        accessToken: token,
        playlistId: remotePlaylistId,
      );
      await _clearQueuedDelete(key: 'deletedPlaylists', id: remotePlaylistId);
    } catch (e) {
      debugPrint('YouTube push delete failed: $e');
    }
  }

  Future<String?> pushAddSong({
    required String remotePlaylistId,
    required String videoId,
  }) async {
    try {
      final token = await _getAccessToken();
      if (token == null) return null;
      return await _api.addPlaylistItem(
        accessToken: token,
        playlistId: remotePlaylistId,
        videoId: videoId,
      );
    } catch (e) {
      debugPrint('YouTube push add song failed: $e');
      return null;
    }
  }

  Future<void> pushRemoveSong(String remotePlaylistItemId) async {
    try {
      final token = await _getAccessToken();
      if (token == null) return;
      await _api.deletePlaylistItem(
        accessToken: token,
        playlistItemId: remotePlaylistItemId,
      );
      await _clearQueuedDelete(key: 'deletedItems', id: remotePlaylistItemId);
    } catch (e) {
      debugPrint('YouTube push remove song failed: $e');
    }
  }

  Future<void> pushMoveSong({
    required String remotePlaylistId,
    required String remotePlaylistItemId,
    required String videoId,
    required int position,
  }) async {
    try {
      final token = await _getAccessToken();
      if (token == null) return;
      await _api.movePlaylistItem(
        accessToken: token,
        playlistItemId: remotePlaylistItemId,
        playlistId: remotePlaylistId,
        videoId: videoId,
        position: position,
      );
    } catch (e) {
      debugPrint('YouTube push move song failed: $e');
    }
  }

  Future<void> disconnect() async {
    await _syncQueue;
    await initialize();
    await _googleSignIn.disconnect();
    final box = await SettingsStorageService.getBox();
    await markConnected(null);
    await box.delete(_syncStateKey);
    await box.delete('youtube_last_sync_at');
  }
}
