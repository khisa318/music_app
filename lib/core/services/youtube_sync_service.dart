import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'settings_storage_service.dart';
import 'youtube_data_api.dart';
import '../../features/playlists/data/providers/playlist_album_library_provider.dart';

class YouTubeSyncService {
  YouTubeSyncService._();
  static final YouTubeSyncService instance = YouTubeSyncService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final YouTubeDataApi _api = YouTubeDataApi();
  bool _initialized = false;
  bool _syncing = false;
  String? connectedEmail;

  Future<void> initialize() async {
    if (_initialized) return;
    await _googleSignIn.initialize();
    final box = await SettingsStorageService.getBox();
    connectedEmail = box.get('youtube_connected_email') as String?;
    _initialized = true;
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

  Future<String?> _getAccessToken({bool interactive = false}) async {
    await initialize();
    GoogleSignInAccount? account = await _googleSignIn
        .attemptLightweightAuthentication();
    if (account == null) {
      if (!interactive) return null;
      account = await _googleSignIn.authenticate();
    }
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

  Future<void> syncFromYouTube(
    PlaylistAlbumLibraryProvider library, {
    bool interactive = false,
  }) async {
    if (_syncing) return;
    _syncing = true;
    try {
      final token = await _getAccessToken(interactive: interactive);
      if (token == null) return;
      final playlists = await _api.fetchMyPlaylists(token);
      await library.syncYouTubePlaylists(playlists);
      final box = await SettingsStorageService.getBox();
      await box.put('youtube_last_sync_at', DateTime.now().toIso8601String());
    } catch (e) {
      debugPrint('YouTube auto-sync failed: $e');
      if (interactive) rethrow;
    } finally {
      _syncing = false;
    }
  }

  Future<void> pushPlaylistCreate(
    PlaylistAlbumLibraryProvider library, {
    required String localName,
    required List<Map<String, dynamic>> songs,
  }) async {
    try {
      final token = await _getAccessToken();
      if (token == null) return;
      final remoteId = await _api.createPlaylist(
        accessToken: token,
        title: localName,
      );
      for (final song in songs) {
        final videoId = (song['id'] ?? song['videoId'])?.toString();
        if (videoId == null || videoId.isEmpty) continue;
        final itemId = await _api.addPlaylistItem(
          accessToken: token,
          playlistId: remoteId,
          videoId: videoId,
        );
        song['remotePlaylistItemId'] = itemId;
      }
      await library.markPlaylistSynced(
        localName,
        remotePlaylistId: remoteId,
        songs: songs,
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
    } catch (e) {
      debugPrint('YouTube push remove song failed: $e');
    }
  }

  Future<void> disconnect() async {
    await initialize();
    try {
      await _googleSignIn.disconnect();
    } catch (_) {}
    await markConnected(null);
  }
}
