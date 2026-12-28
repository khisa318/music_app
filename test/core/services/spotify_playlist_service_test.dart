import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/services/spotify_playlist_service.dart';

void main() {
  test(
    'loads the signed-in Spotify library through Web Player GraphQL',
    () async {
      final adapter = _JsonResponseAdapter([
        {
          'data': {
            'me': {
              'libraryV3': {
                'totalCount': 1,
                'items': [
                  {
                    'item': {
                      '__typename': 'PlaylistResponseWrapper',
                      '_uri': 'spotify:playlist:playlist-id',
                      'data': {
                        '__typename': 'Playlist',
                        'name': 'Road Trip',
                        'ownerV2': {
                          'data': {'name': 'Listener'},
                        },
                        'images': {
                          'items': [
                            {
                              'sources': [
                                {'url': 'https://image/small.jpg', 'width': 60},
                                {
                                  'url': 'https://image/large.jpg',
                                  'width': 640,
                                },
                              ],
                            },
                          ],
                        },
                      },
                    },
                  },
                ],
              },
            },
          },
        },
      ]);
      final dio = Dio()..httpClientAdapter = adapter;

      final playlists = await SpotifyPlaylistService(dio: dio)
          .getCurrentUserPlaylists(
            accessToken: 'access-token',
            clientToken: 'client-token',
          );

      expect(playlists, hasLength(1));
      expect(playlists.single.id, 'playlist-id');
      expect(playlists.single.name, 'Road Trip');
      expect(playlists.single.owner, 'Listener');
      expect(playlists.single.thumbnail, 'https://image/large.jpg');
      expect(
        adapter.requests.single.uri.toString(),
        'https://api-partner.spotify.com/pathfinder/v2/query',
      );
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer access-token',
      );
      expect(adapter.requests.single.headers['Client-Token'], 'client-token');
    },
  );

  test('loads authenticated playlist tracks and their metadata', () async {
    final adapter = _JsonResponseAdapter([
      {
        'data': {
          'playlistV2': {
            'name': 'Road Trip',
            'ownerV2': {
              'data': {'name': 'Listener'},
            },
            'images': {
              'items': [
                {
                  'sources': [
                    {'url': 'https://image/cover.jpg', 'width': 640},
                  ],
                },
              ],
            },
            'content': {
              'totalCount': 1,
              'items': [
                {
                  'itemV2': {
                    'data': {
                      'name': 'First Song',
                      'uri': 'spotify:track:track-id',
                      'artists': {
                        'items': [
                          {
                            'profile': {'name': 'First Artist'},
                          },
                        ],
                      },
                      'duration': {'totalMilliseconds': 185000},
                    },
                  },
                },
              ],
            },
          },
        },
      },
    ]);
    final dio = Dio()..httpClientAdapter = adapter;

    final playlist = await SpotifyPlaylistService(dio: dio)
        .getAuthenticatedPlaylist(
          playlistId: 'playlist-id',
          accessToken: 'access-token',
          clientToken: 'client-token',
        );

    expect(playlist.name, 'Road Trip');
    expect(playlist.owner, 'Listener');
    expect(playlist.thumbnail, 'https://image/cover.jpg');
    expect(playlist.trackCount, 1);
    expect(playlist.tracks, hasLength(1));
    expect(playlist.tracks.single.spotifyId, 'track-id');
    expect(playlist.tracks.single.title, 'First Song');
    expect(playlist.tracks.single.artists, 'First Artist');
    expect(playlist.tracks.single.durationMs, 185000);
  });

  test('loads Liked Songs from the authenticated Spotify library', () async {
    final adapter = _JsonResponseAdapter([
      {
        'data': {
          'me': {
            'library': {
              'tracks': {
                'totalCount': 1,
                'items': [
                  {
                    'track': {
                      '_uri': 'spotify:track:liked-track-id',
                      'data': {
                        'name': 'Liked Song',
                        'artists': {
                          'items': [
                            {
                              'profile': {'name': 'Liked Artist'},
                            },
                          ],
                        },
                        'trackDuration': {'totalMilliseconds': 125000},
                      },
                    },
                  },
                ],
              },
            },
          },
        },
      },
    ]);
    final dio = Dio()..httpClientAdapter = adapter;

    final playlist = await SpotifyPlaylistService(
      dio: dio,
    ).getLikedSongs(accessToken: 'access-token', clientToken: 'client-token');

    expect(playlist.id, 'liked-songs');
    expect(playlist.tracks, hasLength(1));
    expect(playlist.tracks.single.spotifyId, 'liked-track-id');
    expect(playlist.tracks.single.title, 'Liked Song');
    expect(playlist.tracks.single.artists, 'Liked Artist');
    expect(playlist.tracks.single.durationMs, 125000);
  });
}

class _JsonResponseAdapter implements HttpClientAdapter {
  _JsonResponseAdapter(this._responses);

  final List<Map<String, dynamic>> _responses;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(_responses.removeAt(0)),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
