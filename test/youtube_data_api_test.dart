import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_app/core/services/youtube_data_api.dart';

void main() {
  test(
    'fetches every playlist and video page using the bearer token',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        final pageToken = request.url.queryParameters['pageToken'];

        if (path.endsWith('/playlists')) {
          return http.Response(
            jsonEncode(
              pageToken == null
                  ? {
                      'items': [
                        {
                          'id': 'PL-one',
                          'etag': 'ETAG-one',
                          'snippet': {
                            'title': 'First playlist',
                            'thumbnails': {
                              'high': {'url': 'https://img/first.jpg'},
                            },
                          },
                        },
                      ],
                      'nextPageToken': 'playlists-next',
                    }
                  : {
                      'items': [
                        {
                          'id': 'PL-two',
                          'snippet': {'title': 'Second playlist'},
                        },
                      ],
                    },
            ),
            200,
          );
        }

        final playlistId = request.url.queryParameters['playlistId'];
        if (playlistId == 'PL-one' && pageToken == null) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'snippet': {
                    'title': 'First song',
                    'channelTitle': 'Artist One',
                    'resourceId': {'videoId': 'video-one'},
                  },
                },
              ],
              'nextPageToken': 'songs-next',
            }),
            200,
          );
        }
        if (playlistId == 'PL-one') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'snippet': {
                    'title': 'Second song',
                    'videoOwnerChannelTitle': 'Artist Two',
                    'resourceId': {'videoId': 'video-two'},
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'items': []}), 200);
      });
      final api = YouTubeDataApi(client: client);

      final playlists = await api.fetchMyPlaylists('test-access-token');

      expect(playlists, hasLength(2));
      expect(playlists.first.id, 'PL-one');
      expect(playlists.first.etag, 'ETAG-one');
      expect(playlists.first.title, 'First playlist');
      expect(playlists.first.thumbnail, 'https://img/first.jpg');
      expect(playlists.first.songs, hasLength(2));
      expect(playlists.first.songs[0]['id'], 'video-one');
      expect(playlists.first.songs[1]['artist'], 'Artist Two');
      expect(playlists.last.songs, isEmpty);
      expect(requests, hasLength(5));
      expect(
        requests.every(
          (request) =>
              request.headers['Authorization'] == 'Bearer test-access-token',
        ),
        isTrue,
      );
      expect(requests.first.url.queryParameters['mine'], 'true');
      expect(
        requests.any(
          (request) =>
              request.url.queryParameters['pageToken'] == 'playlists-next',
        ),
        isTrue,
      );
      api.close();
    },
  );

  test(
    'creates, updates and deletes playlists and items with the bearer token',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST' &&
            request.url.path.endsWith('/playlists')) {
          return http.Response(jsonEncode({'id': 'PL-created'}), 200);
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/playlistItems')) {
          return http.Response(jsonEncode({'id': 'PI-added'}), 200);
        }
        return http.Response('', 204);
      });
      final api = YouTubeDataApi(client: client);

      final id = await api.createPlaylist(
        accessToken: 'test-access-token',
        title: 'New playlist',
      );
      expect(id, 'PL-created');

      await api.updatePlaylist(
        accessToken: 'test-access-token',
        playlistId: id,
        title: 'Renamed playlist',
      );
      final itemId = await api.addPlaylistItem(
        accessToken: 'test-access-token',
        playlistId: id,
        videoId: 'video-one',
      );
      expect(itemId, 'PI-added');

      await api.movePlaylistItem(
        accessToken: 'test-access-token',
        playlistItemId: itemId,
        playlistId: id,
        videoId: 'video-one',
        position: 0,
      );
      await api.deletePlaylistItem(
        accessToken: 'test-access-token',
        playlistItemId: itemId,
      );
      await api.deletePlaylist(
        accessToken: 'test-access-token',
        playlistId: id,
      );

      expect(requests.map((r) => r.method), [
        'POST',
        'PUT',
        'POST',
        'PUT',
        'DELETE',
        'DELETE',
      ]);
      final moveBody = jsonDecode(requests[3].body) as Map<String, dynamic>;
      expect(moveBody['snippet']['position'], 0);
      final updateBody = jsonDecode(requests[1].body) as Map<String, dynamic>;
      expect(updateBody['snippet']['description'], isNull);
      expect(
        requests.every(
          (r) => r.headers['Authorization'] == 'Bearer test-access-token',
        ),
        isTrue,
      );
      final createBody =
          jsonDecode(requests.first.body) as Map<String, dynamic>;
      expect(createBody['snippet']['title'], 'New playlist');
      api.close();
    },
  );

  test('marks expired authorization so the user can reconnect', () async {
    final api = YouTubeDataApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {'message': 'Invalid Credentials'},
          }),
          401,
        ),
      ),
    );

    expect(
      () => api.fetchMyPlaylists('expired-token'),
      throwsA(
        isA<YouTubeDataApiException>()
            .having(
              (error) => error.requiresReconnect,
              'requiresReconnect',
              true,
            )
            .having(
              (error) => error.message,
              'message',
              contains('Reconnect your account'),
            ),
      ),
    );
    api.close();
  });

  test('treats deleting an already missing item as complete', () async {
    final api = YouTubeDataApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {'message': 'Playlist item not found'},
          }),
          404,
        ),
      ),
    );

    await expectLater(
      api.deletePlaylistItem(
        accessToken: 'test-access-token',
        playlistItemId: 'already-deleted',
      ),
      completes,
    );
    api.close();
  });
}
