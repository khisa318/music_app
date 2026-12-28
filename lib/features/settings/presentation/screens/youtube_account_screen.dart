import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';
import 'youtube_cookies_screen.dart';
import 'youtube_login_screen.dart';

class YouTubeAccountScreen extends StatefulWidget {
  const YouTubeAccountScreen({super.key});

  @override
  State<YouTubeAccountScreen> createState() => _YouTubeAccountScreenState();
}

class _YouTubeAccountScreenState extends State<YouTubeAccountScreen> {
  String? _connectedEmail;
  bool _initializing = true;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;
  late final PlaylistAlbumLibraryProvider _playlistLibrary;

  @override
  void initState() {
    super.initState();
    _playlistLibrary = Provider.of<PlaylistAlbumLibraryProvider>(
      context,
      listen: false,
    );
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      await YouTubeSyncService.instance.initialize();
      if (!mounted) return;
      setState(() {
        _connectedEmail = YouTubeSyncService.instance.connectedEmail;
        _initializing = false;
      });
    } catch (error) {
      debugPrint('YouTube session initialization failed: $error');
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _message = YouTubeSyncService.describeAuthError(error);
        _messageIsError = true;
      });
    }
  }

  Future<void> _syncAndImport() async {
    if (_busy) return;
    final playlistLibrary = _playlistLibrary;
    setState(() {
      _busy = true;
      _message = null;
      _messageIsError = false;
    });

    try {
      await YouTubeSyncService.instance.syncFromYouTube(
        playlistLibrary,
        interactive: true,
      );
      if (!mounted) return;
      setState(() {
        _connectedEmail = YouTubeSyncService.instance.connectedEmail;
        final count = playlistLibrary.importedYouTubePlaylists.length;
        _message = 'Synced $count playlists with your YouTube Music session.';
        _messageIsError = false;
      });
    } catch (error) {
      debugPrint('YouTube playlist sync failed: $error');
      if (!mounted) return;
      setState(() {
        _message = YouTubeSyncService.describeAuthError(error);
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLogin() async {
    final connected = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const YouTubeLoginScreen(showSkip: false),
      ),
    );
    if (connected == true && mounted) {
      await _restoreSession();
    }
  }

  Future<void> _openCookies() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const YouTubeCookiesScreen()),
    );
    if (mounted) await _restoreSession();
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await YouTubeSyncService.instance.disconnect();
      if (!mounted) return;
      setState(() {
        _connectedEmail = null;
        _message =
            'YouTube session disconnected. Imported playlists remain saved on '
            'this device.';
        _messageIsError = false;
      });
    } catch (error) {
      debugPrint('YouTube disconnect failed: $error');
      if (!mounted) return;
      setState(() {
        _message = 'Could not disconnect YouTube: $error';
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final connectedEmail = _connectedEmail;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('YouTube Music'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Sign in to YouTube Music to sync your playlists with MusiX. '
              'When connected, playlist changes can mirror to YouTube and '
              'MusiX auto-syncs on app start.',
              style: ImmersiveTokens.body.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Uses your Google session cookies with SAPISIDHASH signatures, '
              'the same model as BitChord. No Google Cloud OAuth configuration '
              'is needed. Cookies expire periodically; reconnect when YouTube '
              'asks for sign-in again. Playback is subject to YouTube '
              'availability and verification.',
              style: ImmersiveTokens.caption.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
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
                              ? 'Checking YouTube session...'
                              : connectedEmail ?? 'Not connected',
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
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _initializing || _busy
                        ? null
                        : connectedEmail == null
                        ? _openLogin
                        : _syncAndImport,
                    icon: Icon(
                      connectedEmail == null
                          ? Icons.login_rounded
                          : Icons.sync_rounded,
                    ),
                    label: Text(
                      connectedEmail == null
                          ? 'Connect and import'
                          : 'Sync playlists',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _initializing || _busy ? null : _openCookies,
                    icon: const Icon(Icons.cookie_outlined),
                    label: const Text('Paste browser cookies'),
                  ),
                  if (connectedEmail != null) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _busy ? null : _disconnect,
                      icon: const Icon(Icons.link_off_rounded),
                      label: const Text('Disconnect YouTube'),
                    ),
                  ],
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
            const SizedBox(height: 20),
            Consumer<PlaylistAlbumLibraryProvider>(
              builder: (context, provider, child) {
                final playlists = provider.importedYouTubePlaylists;
                return Text(
                  '${playlists.length} imported playlist${playlists.length == 1 ? '' : 's'}',
                  style: ImmersiveTokens.bodyStrong,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
