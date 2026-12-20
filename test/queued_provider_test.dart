import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:music_app/core/models/song_model.dart';
import 'package:music_app/core/providers/queued_provider.dart';
import 'package:music_app/core/services/queue_storage_service.dart';

SongInfo _song(String id) {
  return SongInfo(
    videoId: id,
    name: id,
    artists: [Artist(name: 'Artist', id: 'artist')],
    thumbnails: const [],
    duration: const Duration(minutes: 3),
  );
}

void main() {
  late Directory hiveDirectory;

  setUpAll(() async {
    hiveDirectory = await Directory.systemTemp.createTemp(
      'music_app_queue_provider_test_',
    );
    Hive.init(hiveDirectory.path);
    await Hive.openBox<String>('queue_storage');
  });

  tearDownAll(() async {
    await Hive.close();
    await hiveDirectory.delete(recursive: true);
  });

  test(
    'setQueue removes repeated tracks and keeps current selection',
    () async {
      final provider = QueueProvider();
      final songs = [_song('one'), _song('two'), _song('one'), _song('three')];

      provider.setQueue(songs, currentIndex: 3);

      expect(provider.queue.map((song) => song.videoId), [
        'one',
        'two',
        'three',
      ]);
      expect(provider.currentIndex, 2);
      await Hive.box<String>('queue_storage').flush();

      await QueueStorage.saveQueue(
        songs,
        2,
        false,
        'off',
        const [],
        null,
        null,
      );
      final restored = QueueProvider();
      await restored.loadQueue();

      expect(restored.queue.map((song) => song.videoId), [
        'one',
        'two',
        'three',
      ]);
      expect(restored.currentIndex, 0);
    },
  );
}
