import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/settings_storage_service.dart';
import '../../../../core/services/youtube_data_api.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../main_screen/router/display_route.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';

class YouTubeConnectOnboardingScreen extends StatefulWidget {
  const YouTubeConnectOnboardingScreen({super.key});

  @override
  State<YouTubeConnectOnboardingScreen> createState() =>
      _YouTubeConnectOnboardingScreenState();
}

class _YouTubeConnectOnboardingScreenState
    extends State<YouTubeConnectOnboardingScreen> {
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final YouTubeDataApi _api = YouTubeDataApi();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _finish() async {
    final box = await SettingsStorageService.getBox();
    await box.put('first_time', false);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
  }

  Future<void> _connect() async {
    if (_busy) return;
    final playlistLibrary = context.read<PlaylistAlbumLibraryProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await YouTubeSyncService.instance.initialize();
      final account = await _googleSignIn.authenticate();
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
      AppSnackBar.showSuccess(
        context,
        'Connected to YouTube. Imported ${playlists.length} playlists.',
      );
      await _finish();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is YouTubeDataApiException
            ? e.message
            : 'Could not connect to YouTube. Check Google setup and try again.';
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
          TextButton(
            onPressed: _busy ? null : _finish,
            child: const Text(
              'Skip',
              style: TextStyle(color: ImmersiveTokens.textSecondary),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const Icon(
                Icons.play_circle_fill_rounded,
                color: Colors.white,
                size: 56,
              ),
              const SizedBox(height: 24),
              const Text(
                'Connect YouTube Music',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Sign in with Google to sync your YouTube playlists with MusiX. Changes you make here can mirror to YouTube when connected.',
                style: ImmersiveTokens.body.copyWith(
                  color: ImmersiveTokens.textSecondary,
                  height: 1.5,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ],
              const Spacer(),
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
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _busy ? null : _finish,
                  child: const Text(
                    'Not now',
                    style: TextStyle(color: ImmersiveTokens.textSecondary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
