import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_app/core/services/yt_music_api.dart' as yt_music_api;
import 'package:music_app/core/services/youtube_cookie_service.dart';
import 'package:music_app/core/services/youtube_data_api.dart';
import 'package:music_app/core/services/youtube_innertube_api.dart';
import 'package:music_app/core/services/youtube_sync_service.dart';

const String _testCookie = 'SID=abc; SAPISID=secret-token; SESSION_INDEX=1';

Map<String, dynamic> _body(http.Request request) =>
    jsonDecode(request.body) as Map<String, dynamic>;

void main() {
  setUp(() {
    YouTubeCookieService.skipClientRefresh = true;
  });

  tearDown(() {
    YouTubeCookieService.skipClientRefresh = false;
    yt_music_api.setYouTubeMusicCookie(null);
  });

  test(
    'resolveSession verifies signed session and applies identity hints',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/') {
          expect(request.headers['cookie'], _testCookie);
          expect(request.headers['authorization'], startsWith('SAPISIDHASH '));
          return http.Response(
            '"LOGGED_IN":true,"SESSION_INDEX":"1",'
            '"DELEGATED_SESSION_ID":"page-7","DATASYNC_ID":"sync-7",'
            '"VISITOR_DATA":"visitor-7","INNERTUBE_CLIENT_VERSION":"1.9.9"',
            200,
          );
        }
        if (request.url.path.endsWith('/account/account_menu')) {
          expect(request.headers['cookie'], _testCookie);
          expect(request.headers['authorization'], startsWith('SAPISIDHASH '));
          expect(request.headers['x-goog-authuser'], '1');
          expect(request.headers['x-goog-pageid'], 'page-7');
          expect(request.headers['x-goog-visitor-id'], 'visitor-7');
          expect(request.headers['x-youtube-client-version'], '1.9.9');
          expect(
            (_body(request)['context']['client'] as Map)['clientVersion'],
            '1.9.9',
          );
          return http.Response(
            jsonEncode({
              'activeAccountHeaderRenderer': {
                'accountName': {
                  'runs': [
                    {'text': 'Alex'},
                  ],
                },
                'email': {
                  'runs': [
                    {'text': 'alex@example.com'},
                  ],
                },
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });
      final api = YouTubeInnertubeApi(client: client);

      final info = await api.resolveSession(_testCookie);

      expect(info, isNotNull);
      expect(info!.loggedIn, isTrue);
      expect(info.email, 'alex@example.com');
      expect(info.displayName, 'Alex');
      expect(info.authUser, '1');
      expect(info.pageId, 'page-7');
      expect(info.dataSyncId, 'sync-7');
      expect(info.visitorData, 'visitor-7');
      expect(info.clientVersion, '1.9.9');
      expect(api.session, info);
      expect(yt_music_api.headers['x-goog-pageid'], 'page-7');
      expect(yt_music_api.headers['authorization'], startsWith('SAPISIDHASH '));
      expect(requests, hasLength(2));
      client.close();
    },
  );

  test(
    'resolveSession reports logged-out cookies without verifying account',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response('"LOGGED_IN":false', 200);
      });
      final api = YouTubeInnertubeApi(client: client);

      final info = await api.resolveSession(_testCookie);

      expect(info?.loggedIn, isFalse);
      expect(api.session, isNull);
      expect(requests, hasLength(1));
      client.close();
    },
  );

  test(
    'fetchMyPlaylists reads continuations, setVideoId and thumbnails',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        expect(request.headers['cookie'], _testCookie);
        expect(request.headers['authorization'], startsWith('SAPISIDHASH '));
        final body = _body(request);

        if (body['browseId'] == 'FEmusic_liked_playlists') {
          return http.Response(
            jsonEncode({
              'gridRenderer': {
                'items': [
                  {
                    'gridPlaylistRenderer': {
                      'title': {
                        'runs': [
                          {'text': 'My Mix'},
                        ],
                      },
                      'navigationEndpoint': {
                        'browseEndpoint': {'browseId': 'VLPL-one'},
                      },
                      'thumbnails': [
                        {'url': 'https://img/small.jpg', 'width': 100},
                        {'url': 'https://img/large.jpg', 'width': 400},
                      ],
                    },
                  },
                ],
                'continuations': [
                  {
                    'continuationCommand': {'token': 'page-2'},
                  },
                ],
              },
            }),
            200,
          );
        }
        if (body['continuation'] == 'page-2') {
          return http.Response(
            jsonEncode({
              'musicTwoRowItemRenderer': {
                'title': {
                  'runs': [
                    {'text': ' chill playlist '},
                  ],
                },
                'navigationEndpoint': {
                  'browseEndpoint': {'browseId': 'VLPL-two'},
                },
              },
            }),
            200,
          );
        }
        if (body['browseId'] == 'VLPL-one') {
          return http.Response(
            jsonEncode({
              'musicPlaylistShelfRenderer': {
                'contents': [
                  {
                    'musicResponsiveListItemRenderer': {
                      'playlistItemData': {'videoId': 'video-one'},
                      'flexColumns': [
                        {
                          'musicResponsiveListItemFlexColumnRenderer': {
                            'text': {
                              'runs': [
                                {'text': 'Song One'},
                              ],
                            },
                          },
                        },
                        {
                          'musicResponsiveListItemFlexColumnRenderer': {
                            'text': {
                              'runs': [
                                {'text': 'Artist One'},
                              ],
                            },
                          },
                        },
                      ],
                      'fixedColumns': [
                        {
                          'musicResponsiveListItemFixedColumnRenderer': {
                            'text': {'simpleText': '3:20'},
                          },
                        },
                      ],
                      'playlistEditEndpoint': {
                        'actions': [
                          {'setVideoId': 'SET-one'},
                        ],
                      },
                      'thumbnail': {
                        'thumbnails': [
                          {'url': 'https://img/one.jpg', 'width': 120},
                        ],
                      },
                    },
                  },
                ],
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'musicPlaylistShelfRenderer': {}}),
          200,
        );
      });
      final api = YouTubeInnertubeApi(client: client);

      final playlists = await api.fetchMyPlaylists(_testCookie);

      expect(playlists, hasLength(2));
      expect(playlists[0].id, 'PL-one');
      expect(playlists[0].title, 'My Mix');
      expect(playlists[0].thumbnail, 'https://img/large.jpg');
      expect(playlists[0].etag, isNotEmpty);
      expect(playlists[0].songs, hasLength(1));
      expect(playlists[0].songs[0]['id'], 'video-one');
      expect(playlists[0].songs[0]['title'], 'Song One');
      expect(playlists[0].songs[0]['artist'], 'Artist One');
      expect(playlists[0].songs[0]['duration'], 200);
      expect(
        playlists[0].songs[0]['remotePlaylistItemId'],
        'SET-one|video-one',
      );
      expect(playlists[1].id, 'PL-two');
      expect(requests, hasLength(4));
      client.close();
    },
  );

  test('writes playlists and items using Innertube edit actions', () async {
    final requests = <http.Request>[];
    var browseCalls = 0;
    final client = MockClient((request) async {
      requests.add(request);
      expect(request.headers['cookie'], _testCookie);
      expect(request.headers['authorization'], startsWith('SAPISIDHASH '));
      final body = _body(request);
      final path = request.url.path;

      if (path.endsWith('/playlist/create')) {
        return http.Response(jsonEncode({'playlistId': 'PL-created'}), 200);
      }
      if (path.endsWith('/playlist/delete')) {
        return http.Response('{}', 200);
      }
      if (path.endsWith('/browse/edit_playlist')) {
        final actions = body['actions'] as List;
        if (actions.first['action'] == 'ACTION_ADD_VIDEO') {
          return http.Response(
            jsonEncode({
              'playlistEditResults': [
                {
                  'playlistEditVideoAddedResultData': {
                    'videoId': 'video-one',
                    'setVideoId': 'SET-new',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'status': 'STATUS_SUCCEEDED'}), 200);
      }
      if (path.endsWith('/browse')) {
        browseCalls++;
        return http.Response(
          jsonEncode({
            'musicPlaylistShelfRenderer': {
              'contents': [
                {
                  'musicResponsiveListItemRenderer': {
                    'playlistItemData': {'videoId': 'video-one'},
                    'flexColumns': [
                      {
                        'musicResponsiveListItemFlexColumnRenderer': {
                          'text': {
                            'runs': [
                              {'text': 'Song One'},
                            ],
                          },
                        },
                      },
                    ],
                    'playlistEditEndpoint': {
                      'actions': [
                        {'setVideoId': 'SET-one'},
                      ],
                    },
                  },
                },
                {
                  'musicResponsiveListItemRenderer': {
                    'playlistItemData': {'videoId': 'video-two'},
                    'flexColumns': [
                      {
                        'musicResponsiveListItemFlexColumnRenderer': {
                          'text': {
                            'runs': [
                              {'text': 'Song Two'},
                            ],
                          },
                        },
                      },
                    ],
                    'playlistEditEndpoint': {
                      'actions': [
                        {'setVideoId': 'SET-two'},
                      ],
                    },
                  },
                },
              ],
            },
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final api = YouTubeInnertubeApi(client: client);

    final createdId = await api.createPlaylist(
      token: _testCookie,
      title: 'New mix',
    );
    expect(createdId, 'PL-created');
    expect((_body(requests.last)['privacyStatus']), 'PRIVATE');

    await api.updatePlaylist(
      token: _testCookie,
      playlistId: createdId,
      title: 'Renamed mix',
    );
    expect((_body(requests.last)['actions'] as List).single, {
      'action': 'ACTION_SET_PLAYLIST_NAME',
      'playlistName': 'Renamed mix',
    });

    final addedId = await api.addPlaylistItem(
      token: _testCookie,
      playlistId: createdId,
      videoId: 'video-one',
    );
    expect(addedId, 'SET-new|video-one');
    expect((_body(requests.last)['actions'] as List).single, {
      'action': 'ACTION_ADD_VIDEO',
      'addedVideoId': 'video-one',
    });

    await api.deletePlaylistItem(
      token: _testCookie,
      playlistId: createdId,
      playlistItemId: 'SET-one|video-one',
    );
    expect((_body(requests.last)['actions'] as List).single, {
      'action': 'ACTION_REMOVE_VIDEO',
      'removedVideoId': 'video-one',
      'setVideoId': 'SET-one',
    });

    await api.movePlaylistItem(
      token: _testCookie,
      playlistId: createdId,
      playlistItemId: 'SET-two|video-two',
      videoId: 'video-two',
      position: 0,
      orderedRemoteItemIds: ['SET-two|video-two', 'SET-one|video-one'],
    );
    expect(browseCalls, 1);
    expect((_body(requests.last)['actions'] as List).single, {
      'action': 'ACTION_MOVE_VIDEO_BEFORE',
      'setVideoId': 'SET-two',
      'movedSetVideoIdSuccessor': 'SET-one',
    });

    await api.deletePlaylist(token: _testCookie, playlistId: createdId);
    expect(_body(requests.last)['playlistId'], 'PL-created');
    client.close();
  });

  test('connectWithCookie stores a verified session', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final directory = await Directory.systemTemp.createTemp('musix-innertube-');
    Hive.init(directory.path);
    await Hive.openBox<dynamic>('app_settings');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    addTearDown(() async {
      YouTubeSyncService.instanceOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            null,
          );
      await Hive.close();
      await directory.delete(recursive: true);
    });

    final client = MockClient((request) async {
      if (request.url.path == '/') {
        return http.Response('"LOGGED_IN":true', 200);
      }
      return http.Response(
        jsonEncode({
          'activeAccountHeaderRenderer': {
            'email': {
              'runs': [
                {'text': 'alex@example.com'},
              ],
            },
          },
        }),
        200,
      );
    });
    final api = YouTubeInnertubeApi(client: client);
    final sync = YouTubeSyncService.forTesting(api);

    final info = await sync
        .connectWithCookie(_testCookie)
        .timeout(const Duration(seconds: 3));
    expect(info.email, 'alex@example.com');
    expect(sync.connectedEmail, 'alex@example.com');
    client.close();
  });

  test('flags an expired session for reconnect', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {'message': 'Invalid credentials'},
        }),
        401,
      ),
    );
    final api = YouTubeInnertubeApi(client: client);

    expect(
      () => api.fetchMyPlaylists(_testCookie),
      throwsA(
        isA<YouTubeDataApiException>()
            .having((e) => e.requiresReconnect, 'requiresReconnect', isTrue)
            .having(
              (e) => e.message,
              'message',
              contains('Invalid credentials'),
            ),
      ),
    );
    client.close();
  });
}
