import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive_ce/hive.dart';

import '../../../playlists/data/providers/playlist_album_library_provider.dart';

class DailyMix {
  const DailyMix({
    required this.id,
    required this.index,
    required this.songs,
    required this.thumbnailUrl,
  });

  final String id;
  final int index;
  final List<Map<String, dynamic>> songs;
  final String thumbnailUrl;
}

List<DailyMix> buildDailyMixes(
  List<Map<String, dynamic>> recentSongs, {
  int count = 3,
  int maxSongsPerMix = 25,
}) {
  final seen = <String>{};
  final unique = <Map<String, dynamic>>[];
  for (final song in recentSongs) {
    final id = (song['id'] ?? song['videoId'] ?? '').toString();
    if (id.isEmpty || !seen.add(id)) continue;
    unique.add(song);
  }
  if (unique.isEmpty || count < 1) return const [];

  final groups = <List<Map<String, dynamic>>>[];
  final byGenre = <String, List<Map<String, dynamic>>>{};
  for (final song in unique) {
    byGenre.putIfAbsent(_genreKey(song), () => []).add(song);
  }
  final genreKeys = byGenre.keys.toList()
    ..sort((a, b) {
      final cmp = byGenre[b]!.length.compareTo(byGenre[a]!.length);
      return cmp != 0 ? cmp : a.compareTo(b);
    });
  for (final key in genreKeys) {
    groups.add(byGenre[key]!);
  }

  while (groups.length < count) {
    groups.sort((a, b) => b.length.compareTo(a.length));
    final largest = groups.removeAt(0);
    if (largest.length < 2) {
      groups.add(largest);
      break;
    }
    final byArtist = <String, List<Map<String, dynamic>>>{};
    for (final song in largest) {
      byArtist.putIfAbsent(_primaryArtist(song), () => []).add(song);
    }
    if (byArtist.length > 1) {
      final artistKeys = byArtist.keys.toList()
        ..sort(
          (a, b) => byArtist[b]!.length.compareTo(byArtist[a]!.length),
        );
      for (final key in artistKeys) {
        groups.add(byArtist[key]!);
      }
    } else {
      final mid = (largest.length / 2).ceil();
      groups.add(largest.sublist(0, mid));
      groups.add(largest.sublist(mid));
    }
  }

  final buckets = List.generate(count, (_) => <Map<String, dynamic>>[]);
  for (var i = 0; i < groups.length; i++) {
    buckets[i % count].addAll(groups[i]);
  }

  final mixes = <DailyMix>[];
  for (var i = 0; i < buckets.length; i++) {
    final songs = buckets[i].take(maxSongsPerMix).toList();
    if (songs.isEmpty) continue;
    mixes.add(
      DailyMix(
        id: 'daily_mix_${i + 1}',
        index: i + 1,
        songs: songs,
        thumbnailUrl: _thumbnailOf(songs.first),
      ),
    );
  }
  return mixes;
}

String _genreKey(Map<String, dynamic> song) {
  final playlistName = (song['playlistName'] ?? '').toString().trim().toLowerCase();
  if (playlistName.isNotEmpty) return 'context:$playlistName';
  return 'artist:${_primaryArtist(song)}';
}

String _primaryArtist(Map<String, dynamic> song) {
  final artists = song['artists'];
  if (artists is List && artists.isNotEmpty) {
    final first = artists.first;
    if (first is Map) {
      final name = (first['name'] ?? '').toString().trim().toLowerCase();
      if (name.isNotEmpty) return name;
    } else if (first != null) {
      final name = first.toString().trim().toLowerCase();
      if (name.isNotEmpty) return name;
    }
  }
  final artist = (song['artist'] ?? '').toString().trim().toLowerCase();
  return artist.isNotEmpty ? artist : 'unknown';
}

String _thumbnailOf(Map<String, dynamic> song) =>
    (song['thumbnail'] ?? song['thumbnailUrl'] ?? '').toString();

class DailyMixService {
  static const _metaBox = 'daily_mixes';
  static const _songsBox = 'playlist_songs';
  static const _metaKey = 'meta';
  static const int mixCount = 6;
  static const int _maxSongsPerSourcePlaylist = 25;

  /// Gathers songs from both YouTube and Spotify imported playlists, tagging
  /// each with its playlist name so generated mixes reflect both accounts.
  static Future<List<Map<String, dynamic>>> collectSeedSongs(
    PlaylistAlbumLibraryProvider library,
    List<Map<String, dynamic>> recentSongs, {
    int maxSongsPerPlaylist = _maxSongsPerSourcePlaylist,
  }) async {
    final combined = <Map<String, dynamic>>[];
    final seen = <String>{};

    void addSongs(Iterable<Map<String, dynamic>> songs, String? playlistName) {
      for (final song in songs.take(maxSongsPerPlaylist)) {
        final id = (song['id'] ?? song['videoId'] ?? '').toString();
        if (id.isEmpty || !seen.add(id)) continue;
        final tagged = Map<String, dynamic>.from(song);
        if (playlistName != null && playlistName.isNotEmpty) {
          tagged['playlistName'] = playlistName;
        }
        combined.add(tagged);
      }
    }

    addSongs(recentSongs, null);

    for (final playlist in library.savedPlaylists) {
      final source = playlist['source']?.toString() ?? '';
      if (source != 'youtube_data_api' &&
          source != 'youtube_data_api_conflict') {
        continue;
      }
      final key = (playlist['localSongsKey'] ?? playlist['playlistId'] ?? '')
          .toString();
      final name = (playlist['name'] ?? playlist['title'] ?? '').toString();
      if (key.isEmpty || name.isEmpty) continue;
      final songs = await library.getPlaylistSongs(key);
      addSongs(songs, name);
    }

    for (final playlist in library.importedSpotifyPlaylists) {
      final key = (playlist['name'] ?? '').toString();
      if (key.isEmpty) continue;
      final songs = await library.getPlaylistSongs(key);
      addSongs(songs, key);
    }

    return combined;
  }

  static String _signature(List<Map<String, dynamic>> songs) {
    final ids = songs
        .map((song) => (song['id'] ?? song['videoId'] ?? '').toString())
        .join(',');
    return sha1.convert(utf8.encode(ids)).toString();
  }

  Future<List<DailyMix>> ensureDailyMixes(
    List<Map<String, dynamic>> seedSongs, {
    bool force = false,
  }) async {
    final mixesBox = Hive.box<String>(_metaBox);
    final songsBox = Hive.box<String>(_songsBox);
    final today = DateTime.now().toIso8601String().substring(0, 10);

    final signature = _signature(seedSongs);

    if (!force) {
      final cached = mixesBox.get(_metaKey);
      if (cached != null) {
        try {
          final meta = json.decode(cached) as Map<String, dynamic>;
          if (meta['date'] == today &&
              meta['signature'] == signature &&
              meta['ids'] is List) {
            final ids = (meta['ids'] as List).cast<String>();
            final matches = <DailyMix>[];
            for (var i = 0; i < ids.length; i++) {
              final songsJson = songsBox.get(ids[i]);
              if (songsJson == null) break;
              final songs = (json.decode(songsJson) as List)
                  .cast<Map<String, dynamic>>();
              if (songs.isEmpty) break;
              matches.add(
                DailyMix(
                  id: ids[i],
                  index: i + 1,
                  songs: songs,
                  thumbnailUrl: _thumbnailOf(songs.first),
                ),
              );
            }
            if (matches.length == ids.length && matches.isNotEmpty) {
              return matches;
            }
          }
        } catch (_) {}
      }
    }

    final mixes = buildDailyMixes(seedSongs, count: mixCount);
    for (final mix in mixes) {
      await songsBox.put(mix.id, json.encode(mix.songs));
    }
    final activeIds = mixes.map((m) => m.id).toSet();
    for (final key in songsBox.keys) {
      final name = key.toString();
      if (name.startsWith('daily_mix_') && !activeIds.contains(name)) {
        await songsBox.delete(key);
      }
    }
    if (mixes.isEmpty) {
      await mixesBox.delete(_metaKey);
      return const [];
    }
    await mixesBox.put(
      _metaKey,
      json.encode({
        'date': today,
        'signature': signature,
        'ids': mixes.map((m) => m.id).toList(),
      }),
    );
    return mixes;
  }
}
