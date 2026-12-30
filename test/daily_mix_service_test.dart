import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:music_app/core/services/youtube_sync_api.dart';
import 'package:music_app/features/home/data/services/daily_mix_service.dart';
import 'package:music_app/features/playlists/data/providers/playlist_album_library_provider.dart';

Map<String, dynamic> _song(
  String id, {
  String? playlistName,
  String? artist,
}) {
  return {
    'id': id,
    'title': 'Song $id',
    'thumbnail': 'https://example.com/$id.jpg',
    'playlistName': playlistName,
    'artists': artist == null ? [] : [{'name': artist, 'id': artist}],
  };
}

void main() {
  test('buildDailyMixes creates three distinct context mixes and dedupes', () {
    final songs = <Map<String, dynamic>>[
      _song('a1', playlistName: 'Afrobeats'),
      _song('a2', playlistName: 'Afrobeats'),
      _song('a3', playlistName: 'Afrobeats'),
      _song('a1', playlistName: 'Afrobeats'),
      _song('b1', playlistName: 'Gengetone'),
      _song('b2', playlistName: 'Gengetone'),
      _song('c1', playlistName: 'Chill'),
      _song('c2', playlistName: 'Chill'),
      _song('d1', artist: 'Sauti Sol'),
      _song('d2', artist: 'Sauti Sol'),
    ];

    final mixes = buildDailyMixes(songs);

    expect(mixes, hasLength(3));
    expect(mixes.map((m) => m.id), ['daily_mix_1', 'daily_mix_2', 'daily_mix_3']);
    expect(mixes.map((m) => m.index), [1, 2, 3]);

    final allIds = mixes.expand((m) => m.songs.map((s) => s['id'])).toList();
    expect(allIds, hasLength(9));
    expect(allIds.toSet(), allIds.toSet());
    expect(allIds.toSet(), {'a1', 'a2', 'a3', 'b1', 'b2', 'c1', 'c2', 'd1', 'd2'});

    for (final mix in mixes) {
      expect(mix.songs, isNotEmpty);
      expect(mix.thumbnailUrl, 'https://example.com/${mix.songs.first['id']}.jpg');
    }
  });

  test('buildDailyMixes honors song cap', () {
    final songs = List.generate(
      12,
      (i) => _song('s$i', playlistName: 'Same Context'),
    );

    final mixes = buildDailyMixes(songs, maxSongsPerMix: 2);

    expect(mixes, hasLength(3));
    for (final mix in mixes) {
      expect(mix.songs.length, lessThanOrEqualTo(2));
    }
  });

  test('buildDailyMixes returns empty for empty history', () {
    expect(buildDailyMixes(const []), isEmpty);
  });

  group('DailyMixService', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('musix-mixes-');
      Hive.init(directory.path);
      await Hive.openBox<String>('saved_playlists');
      await Hive.openBox<String>('playlist_songs');
      await Hive.openBox<String>('saved_albums');
      await Hive.openBox<String>('created_playlists');
      await Hive.openBox<String>('daily_mixes');
    });

    tearDown(() async {
      await Hive.close();
      await directory.delete(recursive: true);
    });

    test('collectSeedSongs combines local history with YouTube and Spotify imports',
        () async {
      final provider = PlaylistAlbumLibraryProvider();
      await provider.saveCreatedPlaylist(
        'Spotify Chill',
        spotifyPlaylistId: 'sp-chill',
      );
      await Hive.box<String>('playlist_songs').put(
        'Spotify Chill',
        json.encode([_song('sp1', playlistName: 'Spotify Chill')]),
      );
      await provider.syncYouTubePlaylists([
        const YouTubePlaylistImport(
          id: 'PL-yt',
          title: 'YT Afrobeats',
          thumbnail: '',
          songs: [
            {'id': 'yt1', 'title': 'Song yt1', 'duration': 0},
          ],
        ),
      ]);

      final seed = await DailyMixService.collectSeedSongs(
        provider,
        [_song('local1', artist: 'Local Artist')],
      );

      final byId = {for (final s in seed) s['id']: s};
      expect(byId.keys, containsAll({'local1', 'yt1', 'sp1'}));
      expect(byId['yt1']!['playlistName'], 'YT Afrobeats');
      expect(byId['sp1']!['playlistName'], 'Spotify Chill');
    });

    test('ensureDailyMixes refreshes when imported playlists change', () async {
      final service = DailyMixService();

      final first = await service.ensureDailyMixes(
        [_song('a1', playlistName: 'Afrobeats')],
      );
      expect(first, isNotEmpty);
      final cached = await service.ensureDailyMixes(
        [_song('a1', playlistName: 'Afrobeats')],
      );
      expect(cached.map((m) => m.id), first.map((m) => m.id));

      final updated = await service.ensureDailyMixes([
        _song('a1', playlistName: 'Afrobeats'),
        _song('b1', playlistName: 'Gengetone'),
      ]);
      expect(
        updated.expand((m) => m.songs.map((s) => s['id'])),
        contains('b1'),
      );
    });
  });
}
