import 'dart:async';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_components.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/models/song_model.dart';
import '../../../../core/providers/favorite_artist_provider.dart';
import '../../../../core/providers/favorite_song_provider.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/services/spotify_auth_service.dart';
import '../../../../core/services/spotify_playlist_import_service.dart';
import '../../../../core/services/spotify_playlist_service.dart';
import '../../../../core/services/spotify_sync_service.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/content_router.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../../shared/components/songs_options_bottomsheet.dart';
import '../../../artist/presentation/screens/artist_content.dart';
import '../../../playlist_album_content/data/models/local_playlist_content.dart';
import '../../../playlist_album_content/presentation/screens/playlist_album_content_screen.dart';
import '../../../podcasts/data/models/podcast_models.dart';
import '../../../podcasts/data/providers/podcast_provider.dart';
import '../../../podcasts/presentation/screens/podcast_detail_screen.dart';
import '../../../podcasts/presentation/widgets/podcast_player_sheet.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../trending/data/provider/trending_provider.dart';
import '../../data/providers/covers_and_remixes_provider.dart';
import '../../data/providers/home_screen_provider.dart';
import '../../data/providers/personalized_recommendation_provider.dart';
import '../../data/services/home_screen_queue_service.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';
import '../../../playlists/presentation/widgets/create_playlist_bottomsheet.dart';
import '../widgets/download_tracker_banner.dart';
import '../widgets/immersive_home_widgets.dart';
import 'package:music_app/core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;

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
  bool _mixesLoading = false;
  List<SpotifyPlaylist> _spotifyDailyMixes = const [];
  Timer? _mixesRefreshTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    context.read<PlaylistAlbumLibraryProvider>().addListener(
      _scheduleDailyMixesReload,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<FavoriteSongProvider>().loadLikedSongs();
      context.read<PodcastProvider>().initialize();
      _prepareTrending();
      _scheduleCoversLoad();
      _loadDailyMixes();
    });
  }

  @override
  void dispose() {
    context.read<PlaylistAlbumLibraryProvider>().removeListener(
      _scheduleDailyMixesReload,
    );
    _mixesRefreshTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleDailyMixesReload() {
    _mixesRefreshTimer?.cancel();
    _mixesRefreshTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) unawaited(_loadDailyMixes());
    });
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
    final library = context.read<PlaylistAlbumLibraryProvider>();
    final futures = <Future<void>>[
      context.read<HomeScreenProvider>().refreshData(),
      context.read<PersonalizedRecommendationProvider>().refresh(),
      YouTubeSyncService.instance.syncFromYouTube(library),
      SpotifySyncService.instance.sync(library),
      if (_facet == ImmersiveHomeFacet.podcasts)
        context.read<PodcastProvider>().refreshHome(),
    ];

    await Future.wait(futures);
    if (!mounted) return;
    _scheduleCoversLoad();
    await _loadDailyMixes();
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

  void _openSettings() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  void _showWhatsNew() {
    AppSnackBar.showInfo(context, 'app_updates'.tr());
  }

  void _showSongOptions(SongInfo song) {
    showImmersiveModalBottomSheet(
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
      if (title.contains('india') ||
          title.contains('all hits') ||
          title.contains('mix')) {
        return false;
      }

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

  Future<void> _loadDailyMixes() async {
    if (_mixesLoading) return;
    _mixesLoading = true;
    try {
      final tokens = await SpotifyAuthService.instance.tokens();
      final mixes = tokens == null
          ? const <SpotifyPlaylist>[]
          : await SpotifyPlaylistService().getCurrentUserPlaylists(
              accessToken: tokens.accessToken,
              clientToken: tokens.clientToken,
            );
      if (!mounted) return;
      final seen = <String>{};
      setState(() {
        _spotifyDailyMixes = mixes
            .where(
              (playlist) =>
                  playlist.name.toLowerCase().contains('daily mix') &&
                  seen.add(playlist.id),
            )
            .toList();
      });
    } catch (error) {
      debugPrint('Could not load Spotify Daily Mix playlists: $error');
    } finally {
      _mixesLoading = false;
    }
  }

  List<ImmersiveHomeCard> _quickAccessCards(
    PlaylistAlbumLibraryProvider library,
  ) {
    final cards = _importedPlaylistCards(library);
    cards.add(
      ImmersiveHomeCard(
        title: 'create_playlist'.tr(),
        imageUrl: '',
        icon: Icons.add_rounded,
        onTap: () => unawaited(_createPlaylist()),
      ),
    );
    return cards;
  }

  List<ImmersiveHomeCard> _dailyMixCards(HomeScreenProvider home) {
    final cards = <ImmersiveHomeCard>[];
    final seen = <String>{};
    for (final section in home.homeSections) {
      final sectionName = _sectionTitleOf(section);
      final sectionIsMix = sectionName.toLowerCase().contains('mix');
      for (final content in _contentsOf(section)) {
        if (!_typeOf(content).contains('playlist')) continue;
        final title = _nameOf(content);
        if (!sectionIsMix && !title.toLowerCase().contains('mix')) continue;
        final id = content.playlistId?.toString() ?? title;
        if (!seen.add('youtube:$id')) continue;
        cards.add(
          ImmersiveHomeCard(
            title: title,
            subtitle: 'YouTube Music',
            imageUrl: _artworkUrlOf(content),
            onTap: () => _openContent(content),
          ),
        );
      }
    }

    for (final playlist in _spotifyDailyMixes) {
      if (!seen.add('spotify:${playlist.id}')) continue;
      cards.add(
        ImmersiveHomeCard(
          title: playlist.name,
          subtitle: 'Spotify',
          imageUrl: playlist.thumbnail ?? '',
          onTap: () => unawaited(_openSpotifyDailyMix(playlist)),
        ),
      );
    }
    return cards;
  }

  List<ImmersiveHomeCard> _importedPlaylistCards(
    PlaylistAlbumLibraryProvider library,
  ) {
    final entries =
        <
          ({
            String key,
            String title,
            String imageUrl,
            int timestamp,
            bool isImported,
            VoidCallback onOpen,
          })
        >[];
    final seen = <String>{};

    void add({
      required String key,
      required String title,
      required String imageUrl,
      required int timestamp,
      bool isImported = false,
      required VoidCallback onOpen,
    }) {
      final normalized = title.trim().toLowerCase();
      if (normalized.isEmpty || !seen.add('$key:$normalized')) return;
      entries.add((
        key: key,
        title: title,
        imageUrl: imageUrl,
        timestamp: timestamp,
        isImported: isImported,
        onOpen: onOpen,
      ));
    }

    for (final playlist in library.createdPlaylists) {
      final name = (playlist['name'] ?? '').toString();
      add(
        key: 'created',
        title: name,
        imageUrl: (playlist['thumbnail'] ?? '').toString(),
        timestamp:
            DateTime.tryParse(
              playlist['created'] ?? '',
            )?.millisecondsSinceEpoch ??
            0,
        isImported:
            (playlist['spotifyPlaylistId'] ?? '').toString().isNotEmpty ||
            (playlist['youtubePlaylistId'] ?? '').toString().isNotEmpty,
        onOpen: () => _openCreatedPlaylist(playlist),
      );
    }
    for (final playlist in library.savedPlaylists) {
      final source = (playlist['source'] ?? '').toString();
      add(
        key: 'saved',
        title: (playlist['name'] ?? playlist['title'] ?? '').toString(),
        imageUrl: (playlist['thumbnail'] ?? '').toString(),
        timestamp: (playlist['saved_at'] as num?)?.toInt() ?? 0,
        isImported: source.startsWith('youtube_data_api'),
        onOpen: () => _openRecentPlaylist(
          Map<String, dynamic>.from(playlist)..['isPlaylist'] = true,
        ),
      );
    }
    entries.sort((a, b) {
      final imported = (b.isImported ? 1 : 0).compareTo(a.isImported ? 1 : 0);
      return imported != 0 ? imported : b.timestamp.compareTo(a.timestamp);
    });
    final titles = <String>{};
    final cards = <ImmersiveHomeCard>[];
    for (final entry in entries) {
      if (!titles.add(entry.title.trim().toLowerCase())) continue;
      cards.add(
        ImmersiveHomeCard(
          title: entry.title,
          imageUrl: entry.imageUrl,
          onTap: entry.onOpen,
        ),
      );
    }
    return cards;
  }

  Future<void> _openSpotifyDailyMix(SpotifyPlaylist summary) async {
    final library = context.read<PlaylistAlbumLibraryProvider>();
    final imported = library.importedSpotifyPlaylists
        .where(
          (playlist) => playlist['spotifyPlaylistId']?.toString() == summary.id,
        )
        .firstOrNull;
    if (imported != null) {
      _openCreatedPlaylist(imported);
      return;
    }

    try {
      final tokens = await SpotifyAuthService.instance.tokens();
      if (tokens == null) {
        if (mounted) {
          AppSnackBar.showError(
            context,
            'Connect Spotify to import this Daily Mix.',
          );
        }
        return;
      }
      final playlist = await SpotifyPlaylistService().getAuthenticatedPlaylist(
        playlistId: summary.id,
        accessToken: tokens.accessToken,
        clientToken: tokens.clientToken,
      );
      final result = await const SpotifyPlaylistImportService().importPlaylist(
        playlist,
        library,
      );
      if (!mounted) return;
      if (result.emptyMatch) {
        AppSnackBar.showError(context, 'No songs could be matched.');
        return;
      }
      _openLocalPlaylist(
        result.playlistName,
        playlist.name,
        playlist.thumbnail ?? '',
      );
    } catch (error) {
      debugPrint('Could not open Spotify Daily Mix "${summary.name}": $error');
      if (mounted) {
        AppSnackBar.showError(context, 'Could not open this Spotify mix.');
      }
    }
  }

  void _openLocalPlaylist(
    String playlistName,
    String title, [
    String thumbnailUrl = '',
  ]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlaylistAlbumContent(
          content: LocalPlaylistContent(
            playlistName: playlistName,
            name: title,
            thumbnailUrl: thumbnailUrl,
          ),
        ),
      ),
    );
  }

  Future<void> _createPlaylist() async {
    final result = await showImmersiveModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreatePlaylistBottomSheet(),
    );
    if (!mounted) return;

    await context
        .read<PlaylistAlbumLibraryProvider>()
        .loadCreatedPlaylistsWithThumbnails();
    if (result is Map && mounted) {
      _openCreatedPlaylist(Map<String, dynamic>.from(result));
    }
  }

  void _openCreatedPlaylist(Map<String, dynamic> playlist) {
    final name = playlist['name']?.toString();
    if (name == null || name.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlaylistAlbumContent(
          content: LocalPlaylistContent(
            playlistName: name,
            name: name,
            thumbnailUrl: playlist['thumbnail']?.toString() ?? '',
          ),
        ),
      ),
    );
  }

  void _openRecentPlaylist(Map<String, dynamic> playlist) {
    final isPlaylist =
        playlist['isPlaylist'] == null || playlist['isPlaylist'] == true;
    final name = (playlist['name'] ?? playlist['title'] ?? '').toString();
    final playlistId = (playlist['playlistId'] ?? playlist['albumId'] ?? '')
        .toString();
    final thumbnailUrl =
        (playlist['thumbnailUrl'] ?? playlist['thumbnail'] ?? '').toString();
    if (playlist['source'] == 'youtube_data_api') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlaylistAlbumContent(
            content: LocalPlaylistContent(
              playlistName: playlist['localSongsKey']?.toString() ?? playlistId,
              name: name,
              thumbnailUrl: thumbnailUrl,
              isReadOnly: false,
            ),
          ),
        ),
      );
      return;
    }

    final content = isPlaylist
        ? PlaylistDetailed(
            playlistId: playlistId,
            name: name,
            artist: ArtistBasic(name: ''),
            thumbnails: [
              ThumbnailFull(url: thumbnailUrl, width: 1280, height: 720),
            ],
            type: 'Playlist',
          )
        : AlbumDetailed(
            playlistId: playlistId,
            albumId: playlistId,
            name: name,
            artist: ArtistBasic(name: (playlist['artist'] ?? '').toString()),
            thumbnails: [
              ThumbnailFull(url: thumbnailUrl, width: 1280, height: 720),
            ],
            type: 'Album',
          );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlaylistAlbumContent(content: content)),
    );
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
    final player = context.watch<PlayerProvider>();
    final covers = context.watch<CoversAndRemixesProvider>();
    final favoriteArtists = context.watch<FavoriteArtistProvider>();
    final playlistLibrary = context.watch<PlaylistAlbumLibraryProvider>();
    final podcasts = context.watch<PodcastProvider>();
    final trending = context.watch<TrendingProvider>();

    final playingSongId = player.currentSong?.videoId;
    final accent = context.accentColor;
    final sections = _sectionsForFacet(home, _facet);
    final recentPlayedSongs = player.lastPlayedSongs
        .map(SongInfo.fromHistoryMap)
        .whereType<SongInfo>()
        .take(4)
        .toList();
    final quickAccessCards = _quickAccessCards(playlistLibrary);
    final dailyMixCards = _dailyMixCards(home);
    final recentMediaCards = _songCards(
      recentPlayedSongs,
      playlistId: 'recently_played',
      playlistName: 'recently_played'.tr(),
      playingSongId: playingSongId,
      limit: 4,
    );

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
                titleStyle: ImmersiveTokens.headline,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.32),
                    ),
                    image: const DecorationImage(
                      image: AssetImage('assets/app_icon.png'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                collapsed: _collapsed,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded),
                    color: accent,
                    tooltip: 'app_updates'.tr(),
                    onPressed: _showWhatsNew,
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_rounded),
                    color: accent,
                    tooltip: 'settings'.tr(),
                    onPressed: _openSettings,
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
                _facet == ImmersiveHomeFacet.music)
              SliverPadding(
                padding: const EdgeInsets.only(top: 20),
                sliver: SliverToBoxAdapter(
                  child: ImmersiveHomeCardGrid(
                    title: 'quick_access'.tr(),
                    cards: quickAccessCards,
                  ),
                ),
              ),
            if (_facet == ImmersiveHomeFacet.all ||
                _facet == ImmersiveHomeFacet.music) ...[
              if (dailyMixCards.isNotEmpty)
                SliverToBoxAdapter(
                  child: ImmersiveHomeMixGrid(
                    title: 'daily_mix'.tr(),
                    cards: dailyMixCards,
                  ),
                ),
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
                if (recentMediaCards.isNotEmpty)
                  SliverToBoxAdapter(
                    child: ImmersiveHomeCardGrid(
                      title: 'recently_played'.tr(),
                      cards: recentMediaCards,
                    ),
                  ),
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
