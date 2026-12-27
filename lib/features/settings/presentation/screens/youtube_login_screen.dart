import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/youtube_data_api.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';

class YouTubeLoginScreen extends StatefulWidget {
  const YouTubeLoginScreen({super.key, this.onFinish, this.showSkip = true});

  final Future<void> Function()? onFinish;
  final bool showSkip;

  @override
  State<YouTubeLoginScreen> createState() => _YouTubeLoginScreenState();
}

class _YouTubeLoginScreenState extends State<YouTubeLoginScreen> {
  final YouTubeDataApi _api = YouTubeDataApi();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _finish({bool connected = false}) async {
    if (widget.onFinish != null) {
      await widget.onFinish!();
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, connected);
  }

  Future<void> _connect() async {
    if (_busy) return;
    final playlistLibrary = context.read<PlaylistAlbumLibraryProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final connection = await YouTubeSyncService.instance.connectInteractive();
      final playlists = await _api.fetchMyPlaylists(connection.accessToken);
      await playlistLibrary.syncYouTubePlaylists(playlists);
      await YouTubeSyncService.instance.markConnected(connection.account.email);
      if (!mounted) return;
      AppSnackBar.showSuccess(
        context,
        'Connected to YouTube. Imported ${playlists.length} playlists.',
      );
      await _finish(connected: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = YouTubeSyncService.describeAuthError(e);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (widget.showSkip)
            TextButton(
              onPressed: _busy ? null : () => _finish(),
              child: const Text(
                'Skip',
                style: TextStyle(color: ImmersiveTokens.textSecondary),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              const Icon(
                Icons.play_circle_fill_rounded,
                color: Colors.white,
                size: 56,
              ),
              const SizedBox(height: 24),
              const Text(
                'Sign in to YouTube Music',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Choose your Google account to sync your YouTube playlists with '
                'MusiX. Changes you make here can mirror to YouTube when '
                'connected.',
                style: ImmersiveTokens.body.copyWith(
                  color: ImmersiveTokens.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Uses the official Google Sign-In and YouTube Data API '
                '(youtube scope). MusiX does not see your password or store '
                'access tokens.',
                style: ImmersiveTokens.caption.copyWith(
                  color: ImmersiveTokens.textSecondary,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
                const SizedBox(height: 12),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Google setup help'),
                  children: [
                    Text(
                      '1. In Google Cloud Console, enable YouTube Data API v3 '
                      'and configure the OAuth consent screen.\n'
                      '2. Create a Web OAuth client ID and an Android OAuth '
                      'client for com.khisa318.musiX with your signing SHA-1.\n'
                      '3. Place google-services.json in android/app/ (with a '
                      'web OAuth client, client_type: 3), or rebuild with '
                      '--dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>.',
                      style: ImmersiveTokens.caption.copyWith(
                        color: ImmersiveTokens.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _connect,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : const Icon(Icons.login_rounded),
                  label: Text(_busy ? 'Connecting...' : 'Continue with Google'),
                ),
              ),
              if (widget.showSkip) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: _busy ? null : () => _finish(),
                    child: const Text(
                      'Not now',
                      style: TextStyle(color: ImmersiveTokens.textSecondary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
