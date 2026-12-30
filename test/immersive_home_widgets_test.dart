import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/models/song_model.dart';
import 'package:music_app/core/theme/app_theme.dart';
import 'package:music_app/features/home/presentation/widgets/immersive_home_widgets.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.immersiveDarkTheme(const Color(0xFFFF4F7B)),
    home: Scaffold(body: child),
  );
}

SongInfo _song(String id, String name) {
  return SongInfo(
    videoId: id,
    name: name,
    artists: [Artist(name: 'Artist', id: 'artist')],
    thumbnails: const [],
    duration: const Duration(seconds: 180),
  );
}

void main() {
  testWidgets('Immersive home facets report selection', (tester) async {
    ImmersiveHomeFacet? selected;

    await tester.pumpWidget(
      _wrap(
        ImmersiveHomeFacets(
          selected: ImmersiveHomeFacet.all,
          labels: const {
            ImmersiveHomeFacet.all: 'All',
            ImmersiveHomeFacet.music: 'Music',
            ImmersiveHomeFacet.podcasts: 'Podcasts',
            ImmersiveHomeFacet.audiobooks: 'Audiobooks',
          },
          onChanged: (facet) => selected = facet,
        ),
      ),
    );

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Podcasts'), findsOneWidget);

    await tester.tap(find.text('Podcasts'));
    expect(selected, ImmersiveHomeFacet.podcasts);
  });

  testWidgets('Immersive shortcut grid uses two columns on phones', (
    tester,
  ) async {
    SongInfo? played;
    SongInfo? longPressed;

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          child: ImmersiveHomeShortcutGrid(
            songs: [_song('1', 'Track 1'), _song('2', 'Track 2')],
            playingSongId: '1',
            onPlay: (song) => played = song,
            onLongPress: (song) => longPressed = song,
          ),
        ),
      ),
    );

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
    expect(delegate.mainAxisExtent, 64);
    expect(tester.getSize(find.byType(GridView)).height, 64);

    await tester.tap(find.text('Track 1'));
    expect(played?.videoId, '1');

    await tester.longPress(find.text('Track 2'));
    expect(longPressed?.videoId, '2');
  });

  testWidgets('Immersive home cards use compact Spotify-style tiles', (
    tester,
  ) async {
    var opened = false;

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          child: ImmersiveHomeCardGrid(
            cards: [
              ImmersiveHomeCard(
                title: 'Daily Mix',
                imageUrl: '',
                icon: Icons.queue_music_rounded,
                onTap: () => opened = true,
              ),
              const ImmersiveHomeCard(title: 'Made for You', imageUrl: ''),
            ],
          ),
        ),
      ),
    );

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
    expect(delegate.mainAxisExtent, 64);

    await tester.tap(find.text('Daily Mix'));
    expect(opened, isTrue);
  });

  testWidgets('Immersive mix grid shows three columns', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          child: ImmersiveHomeMixGrid(
            title: 'Daily Mix',
            cards: List.generate(
              9,
              (index) =>
                  ImmersiveHomeCard(title: 'Mix ${index + 1}', imageUrl: ''),
            ),
          ),
        ),
      ),
    );

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(delegate.mainAxisExtent, 146);
    expect(find.text('Mix 9'), findsOneWidget);
  });

  testWidgets('Immersive hero carousel shows featured card', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveHeroCarousel(
          cards: [
            ImmersiveHomeCard(
              title: 'Featured Mix',
              subtitle: 'Made for you',
              imageUrl: '',
            ),
          ],
        ),
      ),
    );

    expect(find.text('Featured Mix'), findsOneWidget);
    expect(find.text('MADE FOR YOU'), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('Immersive shelf renders circular artist artwork', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const ImmersiveHomeShelf(
          title: 'Artists',
          cards: [
            ImmersiveHomeCard(
              title: 'Artist One',
              subtitle: 'Artist',
              imageUrl: '',
              isArtist: true,
            ),
          ],
          circularArtwork: true,
        ),
      ),
    );

    expect(find.text('Artists'), findsOneWidget);
    expect(find.text('Artist One'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
  });

  testWidgets('Immersive state view shows retry action', (tester) async {
    var retried = false;

    await tester.pumpWidget(
      _wrap(
        ImmersiveHomeStateView(
          type: ImmersiveHomeStateType.error,
          message: 'Could not load home',
          onRetry: () => retried = true,
        ),
      ),
    );

    expect(find.text('Could not load home'), findsOneWidget);
    expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });
}
