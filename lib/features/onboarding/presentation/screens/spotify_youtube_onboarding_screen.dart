import 'package:flutter/material.dart';

import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/settings_storage_service.dart';
import '../../../../core/services/spotify_auth_service.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../main_screen/router/display_route.dart';
import '../../../settings/presentation/screens/spotify_account_screen.dart';
import '../../../settings/presentation/screens/youtube_login_screen.dart';

class SpotifyYouTubeOnboardingScreen extends StatefulWidget {
  const SpotifyYouTubeOnboardingScreen({super.key});

  @override
  State<SpotifyYouTubeOnboardingScreen> createState() =>
      _SpotifyYouTubeOnboardingScreenState();
}

class _SpotifyYouTubeOnboardingScreenState
    extends State<SpotifyYouTubeOnboardingScreen> {
  bool _youtubeConnected = false;
  bool _spotifyConnected = false;
  bool _checkingConnections = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConnectionState();
  }

  Future<void> _loadConnectionState() async {
    try {
      final connections = await Future.wait<bool>([
        YouTubeSyncService.instance.isConnected,
        SpotifyAuthService.instance.isConnected,
      ]);
      if (!mounted) return;
      setState(() {
        _youtubeConnected = connections[0];
        _spotifyConnected = connections[1];
        _checkingConnections = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checkingConnections = false;
        _error = 'Could not check connected accounts: $error';
      });
    }
  }

  Future<void> _connectYouTube() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final connected = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const YouTubeLoginScreen()),
      );
      if (!mounted) return;
      if (connected == true) {
        setState(() => _youtubeConnected = true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not connect YouTube: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connectSpotify() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const SpotifyAccountScreen()),
      );
      final connected = await SpotifyAuthService.instance.isConnected;
      if (!mounted) return;
      setState(() => _spotifyConnected = connected);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not connect Spotify: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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

  @override
  Widget build(BuildContext context) {
    final hasConnection = _youtubeConnected || _spotifyConnected;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Spotify & YouTube onboarding'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              children: [
                const Icon(
                  Icons.library_music_rounded,
                  color: Colors.white,
                  size: 56,
                ),
                const SizedBox(height: 22),
                Text(
                  'Connect your music',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Connect Spotify, YouTube, both, or skip for now. You can '
                  'choose which account to use and connect the other later.',
                  style: ImmersiveTokens.body.copyWith(
                    color: ImmersiveTokens.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                _serviceCard(
                  icon: Icons.play_circle_fill_rounded,
                  title: 'YouTube',
                  description:
                      'Sync your YouTube playlists and keep them up to date.',
                  connected: _youtubeConnected,
                  onPressed: _connectYouTube,
                ),
                const SizedBox(height: 12),
                _serviceCard(
                  icon: Icons.music_note_rounded,
                  title: 'Spotify',
                  description:
                      'Import playlists and Liked Songs. Tracks are matched '
                      'to YouTube Music for playback in MusiX.',
                  connected: _spotifyConnected,
                  onPressed: _connectSpotify,
                ),
                if (_checkingConnections || _busy) ...[
                  const SizedBox(height: 16),
                  const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _busy || _checkingConnections ? null : _finish,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(hasConnection ? 'Continue' : 'Skip for now'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _serviceCard({
    required IconData icon,
    required String title,
    required String description,
    required bool connected,
    required VoidCallback onPressed,
  }) {
    return ImmersiveLiquidGlass(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 28),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: ImmersiveTokens.bodyStrong)),
              if (connected)
                const Icon(Icons.check_circle_rounded, color: Colors.green),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: ImmersiveTokens.caption.copyWith(
              color: ImmersiveTokens.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _busy || _checkingConnections ? null : onPressed,
            icon: Icon(
              connected ? Icons.settings_rounded : Icons.login_rounded,
            ),
            label: Text(connected ? 'Manage connection' : 'Connect $title'),
          ),
        ],
      ),
    );
  }
}
