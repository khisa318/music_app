import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:music_app/core/services/spotify_auth_service.dart';
import 'package:music_app/core/services/spotify_playlist_service.dart';
import 'package:music_app/core/services/spotify_sync_service.dart';
import 'package:music_app/features/playlists/data/providers/playlist_album_library_provider.dart';

class _FakeAuth implements SpotifySyncAuth {
  @override
  Future<SpotifyAuthTokens?> tokens() async =>
      const SpotifyAuthTokens(accessToken: 'access', clientToken: 'client');
}

class _FakeLibrary implements SpotifySyncLibrary {
  _FakeLibrary(this.playlists, this.likedSongs);

  final Map<String, SpotifyPlaylist> playlists;
  final SpotifyPlaylist likedSongs;

  @override
  Future<List<SpotifyPlaylist>> getCurrentUserPlaylists({
    required String accessToken,
    required String clientToken,
  }) async =>
      playlists.values.toList();

  @override
  Future<SpotifyPlaylist> getLikedSongs({
    required String accessToken,
    required String clientToken,
  }) async =>
      likedSongs;

  @override
  Future<SpotifyPlaylist> getAuthenticatedPlaylist({
    required String playlistId,
    required String accessToken,
    required String clientToken,
  }) async =>
      playlists[playlistId] ??
      const SpotifyPlaylist(
        id: '',
        name: '',
        owner: '',
        thumbnail: null,
        tracks: [],
      );
}

SpotifyPlaylist _playlist(String id, String name, List<String> trackIds) =>
    SpotifyPlaylist(
      id: id,
      name: name,
      owner: 'Me',
      thumbnail: null,
      tracks: [
        for (final trackId in trackIds)
          SpotifyTrack(
            title: 'Track $trackId',
            artists: 'Artist $trackId',
            durationMs: 180000,
            spotifyId: trackId,
          ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('musix-spotify-sync-');
    Hive.init(directory.path);
    await Hive.openBox<String>('saved_playlists');
    await Hive.openBox<String>('playlist_songs');
    await Hive.openBox<String>('saved_albums');
    await Hive.openBox<String>('created_playlists');
    await Hive.openBox<dynamic>('app_settings');
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('auto-imports Liked Songs and every playlist, then syncs changes',
      () async {
    final provider = PlaylistAlbumLibraryProvider();
    final remote = <String, SpotifyPlaylist>{
      'pl-1': _playlist('pl-1', 'Road Trip', ['t1']),
    };
    final service = SpotifySyncService.forTesting(
      auth: _FakeAuth(),
      spotify: _FakeLibrary(remote, _playlist('liked-songs', 'Liked', ['l1'])),
    );

    await service.sync(provider, interactive: true);

    expect(
      provider.importedSpotifyPlaylists.map((p) => p['spotifyPlaylistId']),
      containsAll({'liked-songs', 'pl-1'}),
    );
    final roadTrip = provider.importedSpotifyPlaylists.firstWhere(
      (p) => p['spotifyPlaylistId'] == 'pl-1',
    );
    final roadTripName = roadTrip['name'] as String;
    expect(await provider.getPlaylistSongs(roadTripName), hasLength(1));

    await service.sync(provider, interactive: true);
    expect(provider.importedSpotifyPlaylists, hasLength(2));
    expect(await provider.getPlaylistSongs(roadTripName), hasLength(1));

    remote['pl-1'] = _playlist('pl-1', 'Road Trip', ['t2']);
    await service.sync(provider, interactive: true);

    final songs = await provider.getPlaylistSongs(roadTripName);
    expect(songs, hasLength(1));
    expect(songs.single['spotifyId'], 't2');
  });
}
