import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/youtube_data_api.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';

class YouTubeAccountScreen extends StatefulWidget {
  const YouTubeAccountScreen({super.key});

  @override
  State<YouTubeAccountScreen> createState() => _YouTubeAccountScreenState();
}

class _YouTubeAccountScreenState extends State<YouTubeAccountScreen> {
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final YouTubeDataApi _api = YouTubeDataApi();

  GoogleSignInAccount? _account;
  Future<void>? _initialization;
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
    _restoreAccount();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _restoreAccount() async {
    try {
      await _initializeGoogleSignIn();
      final account = await _googleSignIn.attemptLightweightAuthentication();
      if (!mounted) return;
      setState(() {
        _account = account;
        _initializing = false;
      });
      if (account != null) {
        unawaited(_autoSyncSilently());
      }
    } catch (error) {
      debugPrint('Google Sign-In initialization failed: $error');
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _message =
            'Google Sign-In is not configured for this build. '
            'See docs/google-youtube-auth-plan.md.';
        _messageIsError = true;
      });
    }
  }

  Future<void> _autoSyncSilently() async {
    try {
      await YouTubeSyncService.instance.syncFromYouTube(_playlistLibrary);
    } catch (_) {}
  }

  Future<void> _initializeGoogleSignIn() =>
      _initialization ??= _googleSignIn.initialize();

  Future<void> _connectAndSync() async {
    if (_busy) return;
    final playlistLibrary = _playlistLibrary;
    setState(() {
      _busy = true;
      _message = null;
      _messageIsError = false;
    });

    try {
      await _initializeGoogleSignIn();
      final account = _account ?? await _googleSignIn.authenticate();
      final authorization =
          await account.authorizationClient.authorizationForScopes(const [
            YouTubeDataApi.playlistScope,
          ]) ??
          await account.authorizationClient.authorizeScopes(const [
            YouTubeDataApi.playlistScope,
          ]);
      final playlists = await _api.fetchMyPlaylists(authorization.accessToken);
      await playlistLibrary.syncYouTubePlaylists(playlists);
      await YouTubeSyncService.instance.markConnected(account.email);

      if (!mounted) return;
      setState(() {
        _account = account;
        _message =
            'Synced ${playlists.length} playlists with your YouTube account.';
        _messageIsError = false;
      });
    } catch (error) {
      debugPrint('Google/YouTube playlist sync failed: $error');
      if (!mounted) return;
      setState(() {
        _message = error is YouTubeDataApiException
            ? error.message
            : 'Could not connect or sync. Check Google Sign-In setup and try again.';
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
      await YouTubeSyncService.instance.disconnect();
      if (!mounted) return;
      setState(() {
        _account = null;
        _message =
            'Google access disconnected. Imported playlists remain saved on this device.';
        _messageIsError = false;
      });
    } catch (error) {
      debugPrint('Google disconnect failed: $error');
      if (!mounted) return;
      setState(() {
        _message = 'Could not disconnect Google access: $error';
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = _account;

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
              'Connect Google to sync YouTube playlists with MusiX. When connected, playlist changes can mirror to YouTube and MusiX auto-syncs on app start.',
              style: ImmersiveTokens.body.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Uses the official YouTube Data API (playlist scope). YouTube Music-only surfaces like Home feed/Daily Mix recommendations are not fully controllable via Data API. Playback is still subject to YouTube availability and verification.',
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
                              ? 'Checking Google account...'
                              : account?.email ?? 'Not connected',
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
                    onPressed: _initializing || _busy ? null : _connectAndSync,
                    icon: Icon(
                      account == null
                          ? Icons.login_rounded
                          : Icons.sync_rounded,
                    ),
                    label: Text(
                      account == null ? 'Connect and import' : 'Sync playlists',
                    ),
                  ),
                  if (account != null) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _busy ? null : _disconnect,
                      icon: const Icon(Icons.link_off_rounded),
                      label: const Text('Disconnect Google'),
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
