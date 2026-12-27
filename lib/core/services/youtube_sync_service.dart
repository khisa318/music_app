import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'google_auth_config.dart';
import 'settings_storage_service.dart';
import 'youtube_data_api.dart';
import '../../features/playlists/data/providers/playlist_album_library_provider.dart';

class YouTubeSyncService {
  YouTubeSyncService._();
  static final YouTubeSyncService instance = YouTubeSyncService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final YouTubeDataApi _api = YouTubeDataApi();
  Future<void>? _initialization;
  bool _syncing = false;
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
    return accessTokenForSync(account);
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
    await initialize();
    try {
      await _googleSignIn.disconnect();
    } catch (_) {}
    await markConnected(null);
  }
}
