import 'dart:async';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_components.dart';
import '../../../../core/models/song_model.dart';
import '../../../../core/providers/favorite_artist_provider.dart';
import '../../../../core/providers/favorite_song_provider.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/content_router.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../../shared/components/songs_options_bottomsheet.dart';
import '../../../artist/presentation/screens/artist_content.dart';
import '../../../podcasts/data/models/podcast_models.dart';
import '../../../podcasts/data/providers/podcast_provider.dart';
import '../../../podcasts/presentation/screens/podcast_detail_screen.dart';
import '../../../podcasts/presentation/widgets/podcast_player_sheet.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../trending/data/provider/trending_provider.dart';
import '../../data/providers/covers_and_remixes_provider.dart';
import '../../data/providers/home_screen_provider.dart';
import '../../data/providers/personalized_recommendation_provider.dart';
import '../../data/services/home_screen_queue_service.dart';
import '../widgets/download_tracker_banner.dart';
import '../widgets/immersive_home_widgets.dart';

class ImmersiveHomeScreen extends StatefulWidget {
  const ImmersiveHomeScreen({super.key});

  @override
  State<ImmersiveHomeScreen> createState() => _ImmersiveHomeScreenState();
}

class _ImmersiveHomeScreenState extends State<ImmersiveHomeScreen> {
  final ScrollController _scrollController = ScrollController();
  ImmersiveHomeFacet _facet = ImmersiveHomeFacet.all;
  bool _collapsed = false;
  bool _coversLoadScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<FavoriteSongProvider>().loadLikedSongs();
      context.read<PodcastProvider>().initialize();
      _prepareTrending();
      _scheduleCoversLoad();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final collapsed = _scrollController.offset > 120;
    if (collapsed != _collapsed && mounted) {
      setState(() => _collapsed = collapsed);
    }
  }

  Future<void> _prepareTrending() async {
    final provider = context.read<TrendingProvider>();
    if (provider.countries.isEmpty) return;

    final country = provider.countries.first;
    if (provider.selectedCountry?.playlistId != country.playlistId) {
      await provider.setSelectedCountry(country);
    }
    if (!mounted) return;

    if (provider.getTrendingSongs(country.playlistId).isEmpty) {
      provider.loadTrendingSongs(country.playlistId);
    }
  }

  void _scheduleCoversLoad() {
    if (_coversLoadScheduled) return;
    _coversLoadScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _coversLoadScheduled = false;
      if (!mounted) return;

      final player = context.read<PlayerProvider>();
      if (player.isLoadingLastPlayedSongs || player.lastPlayedSongs.isEmpty) {
        return;
      }

      context.read<CoversAndRemixesProvider>().load(player.lastPlayedSongs);
    });
  }

  Future<void> _onRefresh() async {
    final futures = <Future<void>>[
      context.read<HomeScreenProvider>().refreshData(),
      context.read<PersonalizedRecommendationProvider>().refresh(),
      if (_facet == ImmersiveHomeFacet.podcasts)
        context.read<PodcastProvider>().refreshHome(),
    ];

    await Future.wait(futures);
    if (!mounted) return;
    _scheduleCoversLoad();
  }

  String _translateWithFallback(String key) {
    final translated = key.tr();
    return translated == key ? 'home'.tr() : translated;
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return _translateWithFallback('good_morning');
    if (hour < 18) return _translateWithFallback('good_afternoon');
    return _translateWithFallback('good_evening');
  }

  Map<ImmersiveHomeFacet, String> _facetLabels() => {
    ImmersiveHomeFacet.all: 'all'.tr(),
    ImmersiveHomeFacet.music: _translateWithFallback('music'),
    ImmersiveHomeFacet.podcasts: 'podcasts'.tr(),
    ImmersiveHomeFacet.audiobooks: _translateWithFallback('audiobooks'),
  };

  void _openContent(dynamic content) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ContentRouter(content: content)));
  }

  void _openProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  void _showWhatsNew() {
    AppSnackBar.showInfo(context, 'app_updates'.tr());
  }

  void _showSongOptions(SongInfo song) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SafeArea(
        top: false,
        child: SongOptionsBottomSheet(
          song: song,
          isDarkMode: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }

  Future<void> _playSong(
    SongInfo song,
    String playlistId,
    String playlistName,
  ) async {
    try {
      await HomeScreenQueueService(
        context,
      ).playSong(song, playlistId, playlistName: playlistName);
    } catch (_) {
      if (!mounted) return;
      AppSnackBar.showError(context, 'failed_to_play_song_error'.tr());
    }
  }

  String _typeOf(dynamic value) {
    try {
      return value.type?.toString().toLowerCase() ?? '';
    } catch (_) {
      return '';
    }
  }

  String _nameOf(dynamic value) {
    try {
      return (value.name ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  List<dynamic> _thumbnailsOf(dynamic value) {
    try {
      final thumbnails = value.thumbnails;
      return thumbnails is List ? thumbnails : const [];
    } catch (_) {
      return const [];
    }
  }

  String _thumbnailUrlOf(dynamic thumbnail) {
    try {
      return (thumbnail.url ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  String _artworkUrlOf(dynamic value) {
    final thumbnails = _thumbnailsOf(value);
    if (thumbnails.isEmpty) return '';
    return _thumbnailUrlOf(thumbnails.last);
  }

  String _contentSubtitle(dynamic content) {
    final type = _typeOf(content);
    if (type.contains('artist')) return 'artists'.tr();
    if (type.contains('album')) return 'saved_albums'.tr();
    if (type.contains('playlist')) return 'playlists'.tr();
    if (type.contains('song')) return 'songs'.tr();
    return '';
  }

  bool _matchesFacet(dynamic content, ImmersiveHomeFacet facet) {
    final type = _typeOf(content);
    switch (facet) {
      case ImmersiveHomeFacet.all:
        return true;
      case ImmersiveHomeFacet.music:
        return !type.contains('podcast') &&
            !type.contains('audiobook') &&
            !type.contains('audio_book');
      case ImmersiveHomeFacet.podcasts:
        return type.contains('podcast');
      case ImmersiveHomeFacet.audiobooks:
        return type.contains('audiobook') || type.contains('audio_book');
    }
  }

  List<dynamic> _contentsOf(dynamic section) {
    try {
      final contents = section.contents;
      return contents is List ? contents : const [];
    } catch (_) {
      return const [];
    }
  }

  String _sectionTitleOf(dynamic section) {
    try {
      return (section.title ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  List<dynamic> _sectionsForFacet(
    HomeScreenProvider home,
    ImmersiveHomeFacet facet,
  ) {
    return home.carouselSections.where((section) {
      final title = _sectionTitleOf(section).toLowerCase();
      if (title.contains('india') || title.contains('all hits')) return false;

      return _contentsOf(section).any(
        (content) =>
            !_typeOf(content).contains('song') && _matchesFacet(content, facet),
      );
    }).toList();
  }

  List<ImmersiveHomeCard> _contentCards(
    List<dynamic> contents,
    ImmersiveHomeFacet facet,
  ) {
    return contents
        .where(
          (content) =>
              !_typeOf(content).contains('song') &&
              _matchesFacet(content, facet),
        )
        .map((content) {
          return ImmersiveHomeCard(
            title: _nameOf(content),
            subtitle: _contentSubtitle(content),
            imageUrl: _artworkUrlOf(content),
            isArtist: _typeOf(content).contains('artist'),
            onTap: () => _openContent(content),
          );
        })
        .toList();
  }

  SongInfo _songInfoFromMap(Map<String, dynamic> map) {
    final artists = map['artists'];
    final parsedArtists = artists is List
        ? artists
              .map(
                (artist) => Artist(
                  name: artist is Map ? (artist['name'] ?? '').toString() : '',
                  id: artist is Map ? (artist['id'] ?? '').toString() : '',
                ),
              )
              .toList()
        : <Artist>[
            Artist(
              name: (map['artist'] ?? '').toString(),
              id: (map['artistId'] ?? '').toString(),
            ),
          ];

    return SongInfo(
      videoId: (map['id'] ?? map['videoId'] ?? '').toString(),
      name: (map['title'] ?? map['name'] ?? '').toString(),
      artists: parsedArtists,
      thumbnails: [
        Thumbnail(
          url: (map['thumbnail'] ?? '').toString(),
          width: 480,
          height: 360,
        ),
      ],
      duration: Duration(seconds: map['duration'] ?? 0),
    );
  }

  List<SongInfo> _shortcutSongs(
    HomeScreenProvider home,
    PersonalizedRecommendationProvider recommendations,
    PlayerProvider player,
  ) {
    final seen = <String>{};
    final songs = <SongInfo>[];

    void addAll(Iterable<SongInfo> candidates) {
      for (final song in candidates) {
        if (song.videoId.isEmpty || !seen.add(song.videoId)) continue;
        songs.add(song);
        if (songs.length >= 8) return;
      }
    }

    addAll(home.listenAgainSongs);
    for (final section in recommendations.sections) {
      addAll(section.songs);
      if (songs.length >= 8) break;
    }
    if (songs.length < 8) {
      addAll(player.lastPlayedSongs.map(_songInfoFromMap));
    }

    return songs.take(8).toList();
  }

  List<ImmersiveHomeCard> _songCards(
    Iterable<SongInfo> songs, {
    required String playlistId,
    required String playlistName,
    required String? playingSongId,
    int limit = 9,
  }) {
    return songs.take(limit).map((song) {
      final playing = playingSongId == song.videoId;
      final artists = song.artists
          .map((artist) => artist.name)
          .where((name) => name.isNotEmpty)
          .join(', ');

      return ImmersiveHomeCard(
        title: song.name,
        subtitle: artists,
        imageUrl: song.thumbnails.isEmpty ? '' : song.thumbnails.last.url,
        isPlaying: playing,
        onTap: () => unawaited(_playSong(song, playlistId, playlistName)),
        onLongPress: () => _showSongOptions(song),
      );
    }).toList();
  }

  List<ImmersiveHomeCard> _favoriteArtistCards(
    FavoriteArtistProvider provider,
  ) {
    return provider.favoriteArtists.map((artist) {
      final name = (artist['name'] ?? 'unknown_artist'.tr()).toString();

      return ImmersiveHomeCard(
        title: name,
        subtitle: 'artists'.tr(),
        imageUrl: (artist['thumbnailUrl'] ?? '').toString(),
        isArtist: true,
        onTap: () {
          final detailed = ArtistDetailed(
            artistId: (artist['artistId'] ?? '').toString(),
            name: name,
            thumbnails: [
              ThumbnailFull(
                url: (artist['thumbnailUrl'] ?? '').toString(),
                width: 0,
                height: 0,
              ),
            ],
            type: '',
          );

          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ArtistContent(artist: detailed)),
          );
        },
      );
    }).toList();
  }

  List<ImmersiveHomeCard> _podcastShowCards(List<PodcastShow> shows) {
    return shows.map((show) {
      return ImmersiveHomeCard(
        title: show.title,
        subtitle: show.displayPublisher,
        imageUrl: show.artworkUrl,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PodcastDetailScreen(show: show)),
          );
        },
      );
    }).toList();
  }

  List<ImmersiveHomeCard> _continueListeningCards(
    PodcastProvider provider,
    String? playingSongId,
  ) {
    return provider.continueListening.take(9).map((item) {
      final song = item.episode.toSongInfo();

      return ImmersiveHomeCard(
        title: item.episode.title,
        subtitle: item.episode.showTitle,
        imageUrl: item.episode.imageUrl,
        isPlaying: playingSongId == item.episode.id,
        onTap: () async {
          await provider.playEpisode(item.episode);
          if (!mounted) return;
          PodcastPlayerSheet.show(context);
        },
        onLongPress: () => _showSongOptions(song),
      );
    }).toList();
  }

  Widget _stateSliver(
    ImmersiveHomeStateType type,
    String message, {
    VoidCallback? onRetry,
  }) {
    return SliverToBoxAdapter(
      child: ImmersiveHomeStateView(
        type: type,
        message: message,
        onRetry: onRetry,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeScreenProvider>();
    final recommendations = context.watch<PersonalizedRecommendationProvider>();
    final player = context.watch<PlayerProvider>();
    final covers = context.watch<CoversAndRemixesProvider>();
    final favoriteArtists = context.watch<FavoriteArtistProvider>();
    final podcasts = context.watch<PodcastProvider>();
    final trending = context.watch<TrendingProvider>();

    final playingSongId = player.currentSong?.videoId;
    final accent = context.accentColor;

    final sections = _sectionsForFacet(home, _facet);
    final heroCards = sections.isEmpty
        ? <ImmersiveHomeCard>[]
        : _contentCards(_contentsOf(sections.first), _facet).take(5).toList();
    final shortcutSongs = _shortcutSongs(home, recommendations, player);

    return Scaffold(
      body: RefreshIndicator(
        color: accent,
        onRefresh: _onRefresh,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: ImmersiveTopBar(
                title: _greeting(),
                collapsed: _collapsed,
                onProfileTap: _openProfile,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded),
                    color: accent,
                    tooltip: 'app_updates'.tr(),
                    onPressed: _showWhatsNew,
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: ImmersiveHomeFacets(
                selected: _facet,
                labels: _facetLabels(),
                onChanged: (facet) => setState(() => _facet = facet),
              ),
            ),
            const SliverToBoxAdapter(child: HomeDownloadBanner()),
            if (_facet == ImmersiveHomeFacet.all ||
                _facet == ImmersiveHomeFacet.music) ...[
              if (home.isHomeSectionsLoading && home.homeSections.isEmpty)
                _stateSliver(
                  ImmersiveHomeStateType.loading,
                  'no_cached_data'.tr(),
                )
              else if (home.error.isNotEmpty && home.homeSections.isEmpty)
                _stateSliver(
                  ImmersiveHomeStateType.error,
                  home.error,
                  onRetry: _onRefresh,
                )
              else ...[
                if (heroCards.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHeroCarousel(cards: heroCards),
                  ),
                if (shortcutSongs.isEmpty &&
                    !player.isLoadingLastPlayedSongs &&
                    !home.isHomeSectionsLoading)
                  _stateSliver(
                    ImmersiveHomeStateType.empty,
                    'recently_played'.tr(),
                  )
                else
                  SliverToBoxAdapter(
                    child: ImmersiveHomeShortcutGrid(
                      songs: shortcutSongs,
                      playingSongId: playingSongId,
                      title: 'recently_played'.tr(),
                      onPlay: (song) => unawaited(
                        _playSong(
                          song,
                          'recently_played',
                          'recently_played'.tr(),
                        ),
                      ),
                      onLongPress: _showSongOptions,
                    ),
                  ),
                ...recommendations.sections.map((section) {
                  final cards = _songCards(
                    section.songs,
                    playlistId: 'personalized',
                    playlistName: 'personalized_suggestion'.tr(),
                    playingSongId: playingSongId,
                  );
                  if (cards.isEmpty) return const SliverToBoxAdapter();

                  return SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: section.title,
                      subtitle: section.subtitle,
                      cards: cards,
                    ),
                  );
                }),
                if (covers.results.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: 'covers_and_remixes'.tr(),
                      cards: _songCards(
                        covers.results,
                        playlistId: 'covers_and_remixes',
                        playlistName: 'covers_and_remixes'.tr(),
                        playingSongId: playingSongId,
                      ),
                    ),
                  ),
                if (favoriteArtists.favoriteArtists.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: 'favorite_artists'.tr(),
                      cards: _favoriteArtistCards(favoriteArtists),
                      circularArtwork: true,
                    ),
                  ),
                ..._trendingSlivers(trending, playingSongId),
                ...sections.skip(1).map((section) {
                  final cards = _contentCards(_contentsOf(section), _facet);
                  if (cards.isEmpty) return const SliverToBoxAdapter();

                  return SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: _sectionTitleOf(section),
                      cards: cards,
                    ),
                  );
                }),
              ],
            ] else if (_facet == ImmersiveHomeFacet.podcasts) ...[
              if (podcasts.isHomeLoading &&
                  podcasts.featuredShows.isEmpty &&
                  podcasts.trendingShows.isEmpty)
                _stateSliver(
                  ImmersiveHomeStateType.loading,
                  'podcasts_subtitle'.tr(),
                )
              else if (podcasts.homeHasError &&
                  podcasts.featuredShows.isEmpty &&
                  podcasts.trendingShows.isEmpty)
                _stateSliver(
                  ImmersiveHomeStateType.error,
                  'podcast_load_error'.tr(),
                  onRetry: podcasts.refreshHome,
                )
              else ...[
                if (podcasts.featuredShows.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: 'podcasts'.tr(),
                      subtitle: 'podcasts_subtitle'.tr(),
                      cards: _podcastShowCards(podcasts.featuredShows),
                    ),
                  ),
                if (podcasts.trendingShows.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: 'trending'.tr(),
                      cards: _podcastShowCards(podcasts.trendingShows),
                    ),
                  ),
                if (podcasts.continueListening.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHomeShelf(
                      title: 'recently_played'.tr(),
                      cards: _continueListeningCards(podcasts, playingSongId),
                    ),
                  ),
                if (podcasts.featuredShows.isEmpty &&
                    podcasts.trendingShows.isEmpty &&
                    podcasts.continueListening.isEmpty)
                  _stateSliver(
                    ImmersiveHomeStateType.empty,
                    'no_songs_found'.tr(),
                  ),
              ],
            ] else ...[
              ...sections.map((section) {
                final cards = _contentCards(_contentsOf(section), _facet);
                if (cards.isEmpty) return const SliverToBoxAdapter();

                return SliverToBoxAdapter(
                  child: ImmersiveHomeShelf(
                    title: _sectionTitleOf(section),
                    cards: cards,
                  ),
                );
              }),
              if (sections.isEmpty)
                _stateSliver(
                  ImmersiveHomeStateType.empty,
                  'no_songs_found'.tr(),
                ),
            ],
            const SliverToBoxAdapter(child: ImmersiveBottomClearance()),
          ],
        ),
      ),
    );
  }

  List<Widget> _trendingSlivers(
    TrendingProvider trending,
    String? playingSongId,
  ) {
    final country = trending.selectedCountry;
    if (country == null) return const [];

    final playlistId = country.playlistId;
    if (trending.isLoading(playlistId) &&
        trending.getTrendingSongs(playlistId).isEmpty) {
      return [_stateSliver(ImmersiveHomeStateType.loading, 'trending'.tr())];
    }

    final cards = _songCards(
      trending.getTrendingSongs(playlistId),
      playlistId: playlistId,
      playlistName: '${country.name} Trending',
      playingSongId: playingSongId,
    );
    if (cards.isEmpty) return const [];

    return [
      SliverToBoxAdapter(
        child: ImmersiveHomeShelf(
          title: '${'trending'.tr()} ${country.name}',
          cards: cards,
        ),
      ),
    ];
  }
}
