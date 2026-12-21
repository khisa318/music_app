import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:music_app/features/home/data/providers/home_screen_provider.dart';
import 'package:music_app/hive_registrar.g.dart';

AlbumDetailed _album(String id) {
  return AlbumDetailed(
    name: 'Cached album',
    type: 'MUSIC_PAGE_TYPE_ALBUM',
    playlistId: 'PL_$id',
    thumbnails: [
      ThumbnailFull(url: 'https://example.test/$id.jpg', width: 120, height: 120),
    ],
    artist: ArtistBasic(name: 'Artist'),
    albumId: id,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory hiveDir;

  setUp(() async {
    hiveDir = await Directory.systemTemp.createTemp('home_provider_cache');
    Hive.init(hiveDir.path);
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapters();
    }
    await Hive.openBox<dynamic>('home_sections_cache');
  });

  tearDown(() async {
    await Hive.close();
    if (await hiveDir.exists()) {
      await hiveDir.delete(recursive: true);
    }
  });

  test('cached sections are visible before the first network fetch', () async {
    final box = Hive.box<dynamic>('home_sections_cache');
    final dto = HomeSectionDTO.fromHomeSection(
      HomeSection(title: 'Cached', contents: [_album('a1')]),
    );
    await box.put('homeSectionsV3', [dto]);
    await box.put('lastFetchTimeV3', DateTime.now().millisecondsSinceEpoch);

    final provider = HomeScreenProvider();

    expect(provider.homeSections, isNotEmpty);
    expect(provider.homeSections.first.title, 'Cached');

    await provider.initialize();

    expect(provider.homeSections, isNotEmpty);
    expect(provider.isHomeSectionsLoading, isFalse);
  });

  test('offline miss does not block later retry', () async {
    final provider = HomeScreenProvider();

    await provider.initialize();
    expect(provider.homeSections, isEmpty);
    expect(provider.isOfflineMode, isTrue);

    final box = Hive.box<dynamic>('home_sections_cache');
    final dto = HomeSectionDTO.fromHomeSection(
      HomeSection(title: 'Later', contents: [_album('a2')]),
    );
    await box.put('homeSectionsV3', [dto]);

    await provider.loadHomeSections();

    expect(provider.homeSections, isNotEmpty);
    expect(provider.homeSections.first.title, 'Later');
  });
}
