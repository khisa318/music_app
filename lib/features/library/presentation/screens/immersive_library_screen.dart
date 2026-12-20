import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../library/data/providers/library_provider.dart';
import '../../../library/presentation/screens/library_screen.dart';
import '../../../library/presentation/widgets/library_song_search_delegate.dart';
import '../../../playlist_album_content/data/models/local_playlist_content.dart';
import '../../../playlist_album_content/presentation/screens/playlist_album_content_screen.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';
import '../../../playlists/presentation/screens/playlists_screen.dart';
import '../../../playlists/presentation/widgets/create_playlist_bottomsheet.dart';
import '../../../podcasts/presentation/screens/podcasts_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../widgets/immersive_library_widgets.dart';
import 'package:music_app/core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;

class ImmersiveLibraryScreen extends StatefulWidget {
  const ImmersiveLibraryScreen({super.key});

  @override
  State<ImmersiveLibraryScreen> createState() => ImmersiveLibraryScreenState();
}

class ImmersiveLibraryScreenState extends State<ImmersiveLibraryScreen> {
  int _selectedIndex = 0;
  String _sortBy = 'title';
  bool _sortAscending = true;
  LibraryFavoritesView _favoritesView = LibraryFavoritesView.songs;

  List<String> get _labels => [
    'all_songs'.tr(),
    'playlists'.tr(),
    'recently_played'.tr(),
    'downloads'.tr(),
    'favorites'.tr(),
    'local_music'.tr(),
    'podcasts'.tr(),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final accent = settings.accentColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ImmersiveTokens.gutter,
                12,
                ImmersiveTokens.gutter,
                10,
              ),
              child: Row(
                children: [
                  Text('library'.tr(), style: ImmersiveTokens.largeTitle),
                  const Spacer(),
                  _iconButton(
                    icon: Icons.add_rounded,
                    tooltip: 'create_playlist'.tr(),
                    onPressed: _createPlaylist,
                  ),
                  if (_selectedIndex == 1)
                    _iconButton(
                      icon: settings.isGridView
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      tooltip: settings.isGridView
                          ? 'list_view'.tr()
                          : 'grid_view'.tr(),
                      onPressed: () =>
                          settings.isGridView = !settings.isGridView,
                    ),
                  _iconButton(
                    icon: Icons.search_rounded,
                    tooltip: 'search'.tr(),
                    onPressed: _openSearch,
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.tune_rounded, color: accent),
                    tooltip: 'sort_by'.tr(),
                    onSelected: _applySortOption,
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'title_asc', child: Text('A-Z')),
                      PopupMenuItem(value: 'title_desc', child: Text('Z-A')),
                      PopupMenuItem(
                        value: 'artist_asc',
                        child: Text('Artist A-Z'),
                      ),
                      PopupMenuItem(
                        value: 'duration_desc',
                        child: Text('Duration'),
                      ),
                      PopupMenuItem(
                        value: 'favorites_artists',
                        child: Text('Favourite artists'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ImmersiveLibraryHeaderAction(
                    icon: Icons.person_rounded,
                    label: 'profile'.tr(),
                    onTap: _openProfile,
                  ),
                  const SizedBox(width: 8),
                  ImmersiveLibraryHeaderAction(
                    icon: Icons.podcasts_rounded,
                    label: 'podcasts'.tr(),
                    onTap: _openPodcasts,
                  ),
                ],
              ),
            ),
            ImmersiveLibraryChipRow(
              labels: _labels,
              selectedIndex: _selectedIndex,
              onSelected: (index) => setState(() => _selectedIndex = index),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: _buildPages(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    final accent = context.read<SettingsProvider>().accentColor;

    return IconButton(
      icon: Icon(icon, color: accent),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }

  List<Widget> _buildPages() {
    return [
      LibraryScreen(
        scope: LibrarySongScope.all,
        sortBy: _sortBy,
        sortAscending: _sortAscending,
      ),
      const PlaylistScreen(dense: true),
      LibraryScreen(
        scope: LibrarySongScope.recentlyPlayed,
        sortBy: _sortBy,
        sortAscending: _sortAscending,
      ),
      LibraryScreen(
        scope: LibrarySongScope.downloads,
        sortBy: _sortBy,
        sortAscending: _sortAscending,
      ),
      LibraryScreen(
        scope: LibrarySongScope.favorites,
        sortBy: _sortBy,
        sortAscending: _sortAscending,
        favoritesView: _favoritesView,
      ),
      LibraryScreen(
        scope: LibrarySongScope.localMusic,
        sortBy: _sortBy,
        sortAscending: _sortAscending,
      ),
      const PodcastsScreen(),
    ];
  }

  void _applySortOption(String value) {
    switch (value) {
      case 'title_asc':
        setState(() {
          _sortBy = 'title';
          _sortAscending = true;
        });
      case 'title_desc':
        setState(() {
          _sortBy = 'title';
          _sortAscending = false;
        });
      case 'artist_asc':
        setState(() {
          _sortBy = 'artist';
          _sortAscending = true;
        });
      case 'duration_desc':
        setState(() {
          _sortBy = 'duration';
          _sortAscending = false;
        });
      case 'favorites_artists':
        setState(() {
          _favoritesView = LibraryFavoritesView.artists;
          _selectedIndex = 4;
        });
    }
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
      final playlist = Map<String, dynamic>.from(result);
      final name = playlist['name']?.toString();
      if (name == null || name.isEmpty) return;

      Navigator.of(context).push(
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
  }

  void _openSearch() {
    final library = context.read<LibraryProvider>();

    showSearch(
      context: context,
      delegate: LibrarySongSearchDelegate(
        library.likedSongs,
        library.downloadedSongs,
        library.lastPlayed,
        library.localSongs,
        context.read<SettingsProvider>().accentColor,
      ),
    );
  }

  void _openProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  void _openPodcasts() {
    setState(() => _selectedIndex = 6);
  }
}
