import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_app/core/services/settings_storage_service.dart';
import 'package:music_app/core/services/youtube_data_api.dart';
import 'package:music_app/core/services/youtube_sync_service.dart';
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
    await Hive.openBox<dynamic>('app_settings');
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
    expect(provider.dirtyImportedPlaylists, hasLength(1));

    final syncedLocalUpdatedAt =
        provider.dirtyImportedPlaylists.single['localUpdatedAt'];
    await provider.saveSongToPlaylist('youtube_import:PL-one', {
      'id': 'video-three',
      'title': 'New local song',
      'duration': 0,
    });
    await provider.markPlaylistClean(
      'youtube_import:PL-one',
      syncedLocalUpdatedAt: syncedLocalUpdatedAt,
    );
    expect(provider.dirtyImportedPlaylists, hasLength(1));

    await provider.markPlaylistClean('youtube_import:PL-one');
    expect(provider.dirtyImportedPlaylists, isEmpty);
  });

  test(
    'keeps dirty local playlists when YouTube deletes the remote copy',
    () async {
      final provider = PlaylistAlbumLibraryProvider();
      await provider.syncYouTubePlaylists([
        const YouTubePlaylistImport(
          id: 'PL-removed',
          title: 'Keep locally',
          thumbnail: '',
          songs: [
            {'id': 'video-one', 'title': 'Song', 'duration': 0},
          ],
        ),
      ]);
      await provider.renameYouTubePlaylist(
        'youtube_import:PL-removed',
        'Local only',
      );

      await provider.syncYouTubePlaylists([]);

      expect(provider.importedYouTubePlaylists, isEmpty);
      expect(provider.savedPlaylists.single['name'], 'Local only');
      expect(provider.savedPlaylists.single['source'], 'local');
      expect(
        await provider.getPlaylistSongs('youtube_import:PL-removed'),
        hasLength(1),
      );
      await provider.deletePlaylist('youtube_import:PL-removed');
      expect(
        await provider.getPlaylistSongs('youtube_import:PL-removed'),
        isEmpty,
      );
    },
  );

  test('persists reordered playlist state until a successful sync', () async {
    final provider = PlaylistAlbumLibraryProvider();
    await provider.syncYouTubePlaylists([
      const YouTubePlaylistImport(
        id: 'PL-order',
        title: 'Ordered',
        thumbnail: '',
        songs: [
          {
            'id': 'video-one',
            'title': 'First',
            'duration': 0,
            'remotePlaylistItemId': 'PI-one',
          },
          {
            'id': 'video-two',
            'title': 'Second',
            'duration': 0,
            'remotePlaylistItemId': 'PI-two',
          },
        ],
      ),
    ]);

    await provider.reorderPlaylistSongs('youtube_import:PL-order', 0, 2);

    expect(provider.dirtyImportedPlaylists.single['orderDirty'], isTrue);
    expect(
      (await provider.getPlaylistSongs(
        'youtube_import:PL-order',
      )).map((song) => song['id']).toList(),
      ['video-two', 'video-one'],
    );
  });

  test(
    'reconciles a created playlist instead of importing a duplicate',
    () async {
      await Hive.box<String>('created_playlists').put(
        'Old mix',
        jsonEncode({
          'name': 'Old mix',
          'source': 'youtube_data_api',
          'remotePlaylistId': 'PL-created',
          'syncState': 'clean',
        }),
      );
      await Hive.box<String>('playlist_songs').put(
        'Old mix',
        jsonEncode([
          {'id': 'old-video', 'title': 'Old song', 'duration': 0},
        ]),
      );
      final provider = PlaylistAlbumLibraryProvider();
      await provider.loadAll(notify: false);

      await provider.syncYouTubePlaylists([
        const YouTubePlaylistImport(
          id: 'PL-created',
          title: 'Renamed remotely',
          thumbnail: '',
          songs: [
            {
              'id': 'remote-video',
              'title': 'Remote song',
              'duration': 0,
              'remotePlaylistItemId': 'PI-remote',
            },
          ],
        ),
      ]);

      expect(provider.createdPlaylists, hasLength(1));
      expect(provider.createdPlaylists.single['name'], 'Renamed remotely');
      expect(provider.importedYouTubePlaylists, isEmpty);
      expect(await provider.getPlaylistSongs('Old mix'), isEmpty);
      expect(
        (await provider.getPlaylistSongs('Renamed remotely')).single['id'],
        'remote-video',
      );

      await provider.syncYouTubePlaylists([]);

      expect(provider.createdPlaylists, isEmpty);
      expect(await provider.getPlaylistSongs('Renamed remotely'), isEmpty);
    },
  );

  test(
    'preserves one remote conflict copy while local edits stay dirty',
    () async {
      final provider = PlaylistAlbumLibraryProvider();
      const original = YouTubePlaylistImport(
        id: 'PL-conflict',
        title: 'Original',
        thumbnail: '',
        songs: [
          {
            'id': 'video-one',
            'title': 'Original song',
            'duration': 0,
            'remotePlaylistItemId': 'PI-one',
          },
        ],
      );
      const remoteChange = YouTubePlaylistImport(
        id: 'PL-conflict',
        title: 'Remote edit',
        thumbnail: '',
        songs: [
          {
            'id': 'video-two',
            'title': 'Remote song',
            'duration': 0,
            'remotePlaylistItemId': 'PI-two',
          },
        ],
      );

      await provider.syncYouTubePlaylists([original]);
      await provider.renameYouTubePlaylist(
        'youtube_import:PL-conflict',
        'Local edit',
      );
      await provider.syncYouTubePlaylists([remoteChange]);
      await provider.syncYouTubePlaylists([remoteChange]);

      final conflictCopies = provider.savedPlaylists
          .where(
            (playlist) => playlist['source'] == 'youtube_data_api_conflict',
          )
          .toList();
      expect(conflictCopies, hasLength(1));
      expect(conflictCopies.single['name'], 'Remote edit (Conflict)');
      expect(provider.importedYouTubePlaylists.single['name'], 'Local edit');
      expect(
        (await provider.getPlaylistSongs(
          'youtube_import:PL-conflict',
        )).single['remotePlaylistItemId'],
        isNull,
      );
      expect(
        await provider.getPlaylistSongs(conflictCopies.single['playlistId']),
        hasLength(1),
      );
      final conflictKey = conflictCopies.single['playlistId'] as String;
      await provider.renameYouTubePlaylist(conflictKey, 'Saved remote version');
      expect(
        provider.savedPlaylists.singleWhere(
          (playlist) => playlist['playlistId'] == conflictKey,
        )['name'],
        'Saved remote version',
      );
      await provider.deletePlaylist(conflictKey);
      expect(await provider.getPlaylistSongs(conflictKey), isEmpty);
    },
  );

  test('queues remote deletes for retry when offline', () async {
    await YouTubeSyncService.instance.queuePlaylistDelete('PL-deleted');
    await YouTubeSyncService.instance.queueItemDelete('PI-deleted');
    await YouTubeSyncService.instance.queuePlaylistDelete('PL-deleted');

    final box = await SettingsStorageService.getBox();
    final raw = box.get('youtube_sync_state') as String;
    final state = jsonDecode(raw) as Map<String, dynamic>;
    expect(state['deletedPlaylists'], ['PL-deleted']);
    expect(state['deletedItems'], ['PI-deleted']);
  });

  test('keeps a playlist dirty when a queued item delete fails', () async {
    final provider = PlaylistAlbumLibraryProvider();
    await provider.syncYouTubePlaylists([
      const YouTubePlaylistImport(
        id: 'PL-delete',
        title: 'Delete item',
        thumbnail: '',
        songs: [
          {
            'id': 'video-one',
            'title': 'Song',
            'duration': 0,
            'remotePlaylistItemId': 'PI-one',
          },
        ],
      ),
    ]);
    await provider.removeSongFromPlaylist(
      'youtube_import:PL-delete',
      'video-one',
    );
    await YouTubeSyncService.instance.queueItemDelete('PI-one');

    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {'message': 'Temporary API failure'},
        }),
        503,
      ),
    );
    final api = YouTubeDataApi(client: client);
    final sync = YouTubeSyncService.forTesting(api);
    await sync.pushPendingLocalChanges(provider, token: 'test-token');

    expect(provider.dirtyImportedPlaylists, hasLength(1));
    final state =
        jsonDecode(
              Hive.box<dynamic>('app_settings').get('youtube_sync_state')
                  as String,
            )
            as Map<String, dynamic>;
    expect(state['deletedItems'], [
      {'itemId': 'PI-one', 'playlistId': 'PL-delete'},
    ]);
    client.close();
  });

  test(
    'retries playlist item creation without duplicating the remote playlist',
    () async {
      final requests = <http.Request>[];
      var failFirstItemInsert = true;
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST' &&
            request.url.path.endsWith('/playlists')) {
          return http.Response(jsonEncode({'id': 'PL-created'}), 200);
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/playlistItems')) {
          if (failFirstItemInsert) {
            failFirstItemInsert = false;
            return http.Response(
              jsonEncode({
                'error': {'message': 'Temporary API failure'},
              }),
              503,
            );
          }
          return http.Response(jsonEncode({'id': 'PI-created'}), 200);
        }
        return http.Response('', 204);
      });
      final api = YouTubeDataApi(client: client);
      final sync = YouTubeSyncService.forTesting(api);
      await Hive.box<String>('created_playlists').put(
        'My mix',
        jsonEncode({
          'name': 'My mix',
          'source': 'local',
          'syncState': 'dirty',
          'localUpdatedAt': 1,
        }),
      );
      await Hive.box<String>('playlist_songs').put(
        'My mix',
        jsonEncode([
          {'id': 'video-one', 'title': 'Song', 'duration': 0},
        ]),
      );
      final provider = PlaylistAlbumLibraryProvider();
      await provider.loadAll(notify: false);

      await sync.pushPendingLocalChanges(provider, token: 'test-token');
      expect(
        provider.dirtyCreatedPlaylists.single['remotePlaylistId'],
        'PL-created',
      );
      expect(provider.dirtyCreatedPlaylists.single['syncState'], 'dirty');

      await sync.pushPendingLocalChanges(provider, token: 'test-token');

      expect(provider.dirtyCreatedPlaylists, isEmpty);
      expect(
        (await provider.getPlaylistSongs(
          'My mix',
        )).single['remotePlaylistItemId'],
        'PI-created',
      );
      expect(
        requests.where(
          (request) =>
              request.method == 'POST' &&
              request.url.path.endsWith('/playlists'),
        ),
        hasLength(1),
      );
      client.close();
    },
  );
}
