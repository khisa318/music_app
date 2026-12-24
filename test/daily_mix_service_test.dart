import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/features/home/data/services/daily_mix_service.dart';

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
}
