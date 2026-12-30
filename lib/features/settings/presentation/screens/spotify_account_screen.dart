import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/spotify_auth_service.dart';
import '../../../../core/services/spotify_playlist_import_service.dart';
import '../../../../core/services/spotify_playlist_service.dart';
import '../../../../core/services/spotify_sync_service.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';
import 'spotify_cookies_screen.dart';
import 'spotify_login_screen.dart';

class SpotifyAccountScreen extends StatefulWidget {
  const SpotifyAccountScreen({super.key});

  @override
  State<SpotifyAccountScreen> createState() => _SpotifyAccountScreenState();
}

class _SpotifyAccountScreenState extends State<SpotifyAccountScreen> {
  static const _likedSongs = SpotifyPlaylist(
    id: 'liked-songs',
    name: 'Liked Songs',
    owner: 'Spotify',
    thumbnail: null,
    tracks: [],
  );

  final _auth = SpotifyAuthService.instance;
  final _spotify = SpotifyPlaylistService();
  final _importer = const SpotifyPlaylistImportService();
  List<SpotifyPlaylist> _playlists = const [];
  bool _initializing = true;
  bool _connected = false;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  Future<bool> _loadLibrary() async {
    try {
      final tokens = await _auth.tokens();
      if (tokens == null) {
        if (!mounted) return false;
        setState(() {
          _connected = false;
          _playlists = const [];
          _initializing = false;
        });
        return false;
      }

      final playlists = await _spotify.getCurrentUserPlaylists(
        accessToken: tokens.accessToken,
        clientToken: tokens.clientToken,
      );
      if (!mounted) return false;
      setState(() {
        _connected = true;
        _playlists = playlists;
        _initializing = false;
      });
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _initializing = false;
        _message = _describeError(error);
        _messageIsError = true;
      });
      return false;
    }
  }

  Future<void> _syncAll() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'Importing your Spotify library...';
      _messageIsError = false;
    });
    final provider = Provider.of<PlaylistAlbumLibraryProvider>(
      context,
      listen: false,
    );
    try {
      await SpotifySyncService.instance.sync(provider, interactive: true);
      if (!mounted) return;
      await _loadLibrary();
      if (!mounted) return;
      setState(() {
        _message =
            'Synced ${provider.importedSpotifyPlaylists.length} Spotify '
            'playlists. They are available in Quick Access and will keep '
            'syncing automatically.';
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = _describeError(error);
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await SpotifyLoginScreen.clearWebSession();
      if (!mounted) return;
      final cookie = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const SpotifyLoginScreen()),
      );
      if (cookie == null || !mounted) return;
      await _auth.connectWithCookie(cookie);
      final loaded = await _loadLibrary();
      if (!mounted || !loaded) return;
      await _syncAll();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = SpotifyAuthService.describeError(error);
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await SpotifyLoginScreen.clearWebSession();
      await _auth.disconnect();
      if (!mounted) return;
      setState(() {
        _connected = false;
        _playlists = const [];
        _message = 'Spotify disconnected.';
        _messageIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = 'Could not disconnect Spotify: $error';
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteCookies() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final connected = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const SpotifyCookiesScreen()),
      );
      if (connected != true || !mounted) return;
      final loaded = await _loadLibrary();
      if (!mounted || !loaded) return;
      await _syncAll();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = SpotifyAuthService.describeError(error);
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importPlaylist(SpotifyPlaylist playlist) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'Loading ${playlist.name}...';
      _messageIsError = false;
    });
    final provider = Provider.of<PlaylistAlbumLibraryProvider>(
      context,
      listen: false,
    );

    try {
      final tokens = await _auth.tokens();
      if (tokens == null) {
        throw const SpotifyAuthException(
          'Your Spotify session has expired. Reconnect Spotify and try again.',
        );
      }
      final fullPlaylist = playlist.id == _likedSongs.id
          ? await _spotify.getLikedSongs(
              accessToken: tokens.accessToken,
              clientToken: tokens.clientToken,
            )
          : await _spotify.getAuthenticatedPlaylist(
              playlistId: playlist.id,
              accessToken: tokens.accessToken,
              clientToken: tokens.clientToken,
            );
      final result = await _importer.importPlaylist(fullPlaylist, provider);

      if (!mounted) return;
      setState(() {
        _message = result.emptyMatch
            ? 'No Spotify tracks could be matched to YouTube Music.'
            : result.hasBackgroundMatching
            ? 'Importing ${result.playlistName}. Remaining tracks will match in the background.'
            : result.partiallyMatched
            ? 'Imported ${result.matchedTracks} of ${result.totalTracks} tracks into ${result.playlistName}.'
            : 'Imported ${result.playlistName}.';
        _messageIsError = result.emptyMatch;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = _describeError(error);
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _describeError(Object error) {
    if (error is SpotifyImportException) {
      return switch (error.type) {
        SpotifyImportError.notFound => 'Spotify playlist was not found.',
        SpotifyImportError.unauthorized =>
          'Spotify authorization expired. Reconnect Spotify and try again.',
        SpotifyImportError.forbidden =>
          'Spotify denied access to your library. Reconnect and try again.',
        SpotifyImportError.network =>
          'Could not load Spotify data. ${error.details ?? ''}'.trim(),
        SpotifyImportError.parse => 'Spotify returned an unreadable response.',
      };
    }
    return SpotifyAuthService.describeError(error);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Spotify'),
        backgroundColor: Colors.transparent,
        actions: [
          if (_connected)
            IconButton(
              tooltip: 'Sync playlists now',
              onPressed: _busy ? null : _syncAll,
              icon: const Icon(Icons.sync_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Sign in to automatically import all your Spotify playlists and '
              'Liked Songs. MusiX matches their tracks to YouTube Music and '
              'keeps them synced in Quick Access.',
              style: ImmersiveTokens.body.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            ImmersiveLiquidGlass(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_circle_outlined, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _initializing
                              ? 'Checking Spotify account...'
                              : _connected
                              ? 'Connected to Spotify'
                              : 'Not connected',
                          style: ImmersiveTokens.bodyStrong,
                        ),
                      ),
                      if (_initializing || _busy)
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (!_connected)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FilledButton.icon(
                          onPressed: _initializing || _busy ? null : _connect,
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('Sign in to Spotify'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _initializing || _busy
                              ? null
                              : _pasteCookies,
                          icon: const Icon(Icons.cookie_outlined),
                          label: const Text('Paste browser cookies'),
                        ),
                      ],
                    )
                  else
                    TextButton.icon(
                      onPressed: _busy ? null : _disconnect,
                      icon: const Icon(Icons.link_off_rounded),
                      label: const Text('Disconnect Spotify'),
                    ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: _messageIsError
                            ? theme.colorScheme.error
                            : ImmersiveTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_connected) ...[
              const SizedBox(height: 24),
              Consumer<PlaylistAlbumLibraryProvider>(
                builder: (context, library, child) {
                  final importedIds = library.importedSpotifyPlaylists
                      .map((p) => p['spotifyPlaylistId']?.toString())
                      .toSet();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Spotify library (${importedIds.length} synced)',
                        style: ImmersiveTokens.bodyStrong,
                      ),
                      const SizedBox(height: 8),
                      _playlistTile(
                        playlist: _likedSongs,
                        icon: Icons.favorite_rounded,
                        isImported: importedIds.contains(_likedSongs.id),
                      ),
                      for (final playlist in _playlists)
                        _playlistTile(
                          playlist: playlist,
                          icon: Icons.queue_music_rounded,
                          isImported: importedIds.contains(playlist.id),
                        ),
                      if (!_initializing && _playlists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'No Spotify playlists were found.',
                            style: ImmersiveTokens.caption.copyWith(
                              color: ImmersiveTokens.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _playlistTile({
    required SpotifyPlaylist playlist,
    required IconData icon,
    required bool isImported,
  }) {
    final subtitle = isImported
        ? 'Synced to Quick Access'
        : playlist.trackCount == null
        ? 'Importing automatically'
        : '${playlist.trackCount} tracks';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ImmersiveLiquidGlass(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: playlist.thumbnail == null
              ? Icon(icon)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    playlist.thumbnail!,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Icon(icon),
                  ),
                ),
          title: Text(playlist.name),
          subtitle: Text(subtitle),
          trailing: isImported
              ? const Icon(Icons.check_circle_rounded, color: Colors.green)
              : IconButton(
                  tooltip: 'Import playlist now',
                  onPressed: _busy ? null : () => _importPlaylist(playlist),
                  icon: const Icon(Icons.download_rounded),
                ),
          onTap: isImported || _busy
              ? null
              : () => _importPlaylist(playlist),
        ),
      ),
    );
  }
}
