import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:music_app/core/services/youtube_data_api.dart';
import 'package:music_app/features/playlists/data/providers/playlist_album_library_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('musix-playlists-');
    Hive.init(directory.path);
    await Hive.openBox<String>('saved_playlists');
    await Hive.openBox<String>('playlist_songs');
    await Hive.openBox<String>('saved_albums');
    await Hive.openBox<String>('created_playlists');
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test(
    'refreshes imported playlists without deleting local saved playlists',
    () async {
      final provider = PlaylistAlbumLibraryProvider();
      await provider.savePlaylist({
        'playlistId': 'manual-playlist',
        'name': 'Saved manually',
      });

      await provider.syncYouTubePlaylists([
        const YouTubePlaylistImport(
          id: 'PL-one',
          title: 'First',
          thumbnail: 'https://img/first.jpg',
          songs: [
            {'id': 'video-one', 'title': 'First song', 'duration': 0},
          ],
        ),
        const YouTubePlaylistImport(
          id: 'PL-two',
          title: 'Second',
          thumbnail: '',
          songs: [
            {'id': 'video-two', 'title': 'Second song', 'duration': 0},
          ],
        ),
      ]);

      expect(provider.importedYouTubePlaylists, hasLength(2));
      expect(
        await provider.getPlaylistSongs('youtube_import:PL-one'),
        hasLength(1),
      );

      await provider.syncYouTubePlaylists([
        const YouTubePlaylistImport(
          id: 'PL-one',
          title: 'Renamed first',
          thumbnail: '',
          songs: [
            {'id': 'video-new', 'title': 'Updated song', 'duration': 0},
          ],
        ),
      ]);

      expect(provider.importedYouTubePlaylists, hasLength(1));
      expect(provider.importedYouTubePlaylists.single['name'], 'Renamed first');
      expect(
        await provider.getPlaylistSongs('youtube_import:PL-one'),
        hasLength(1),
      );
      expect(await provider.getPlaylistSongs('youtube_import:PL-two'), isEmpty);
      expect(
        provider.savedPlaylists.any(
          (playlist) => playlist['playlistId'] == 'manual-playlist',
        ),
        isTrue,
      );
    },
  );

  test('keeps dirty local edits when pulling remote playlists', () async {
    final provider = PlaylistAlbumLibraryProvider();
    await provider.syncYouTubePlaylists([
      const YouTubePlaylistImport(
        id: 'PL-one',
        title: 'Original',
        thumbnail: '',
        songs: [
          {'id': 'video-one', 'title': 'Original song', 'duration': 0},
        ],
      ),
    ]);

    await provider.renameYouTubePlaylist('youtube_import:PL-one', 'Local name');
    await provider.saveSongToPlaylist('youtube_import:PL-one', {
      'id': 'video-two',
      'title': 'Local song',
      'duration': 0,
    });

    await provider.syncYouTubePlaylists([
      const YouTubePlaylistImport(
        id: 'PL-one',
        title: 'Remote name',
        thumbnail: '',
        songs: [
          {'id': 'video-one', 'title': 'Original song', 'duration': 0},
        ],
      ),
    ]);

    expect(provider.importedYouTubePlaylists.single['name'], 'Local name');
    expect(
      await provider.getPlaylistSongs('youtube_import:PL-one'),
      hasLength(2),
    );
  });
}
