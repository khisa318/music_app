import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';
import 'youtube_cookies_screen.dart';

class YouTubeLoginScreen extends StatefulWidget {
  const YouTubeLoginScreen({super.key, this.onFinish, this.showSkip = true});

  final Future<void> Function()? onFinish;
  final bool showSkip;

  @override
  State<YouTubeLoginScreen> createState() => _YouTubeLoginScreenState();
}

class _YouTubeLoginScreenState extends State<YouTubeLoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _finish({bool connected = false}) async {
    if (widget.onFinish != null) {
      await widget.onFinish!();
      return;
    }
    if (!mounted) return;
    Navigator.pop(context, connected);
  }

  Future<void> _openBrowser() async {
    final opened = await launchUrl(
      Uri.parse('https://music.youtube.com/'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      setState(() => _error = 'Could not open YouTube Music in your browser.');
    }
  }

  Future<void> _pasteCookies() async {
    if (_busy) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const YouTubeCookiesScreen()),
    );
    if (!mounted) return;
    try {
      if (!await YouTubeSyncService.instance.isConnected) return;
      await _syncAndFinish();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = YouTubeSyncService.describeAuthError(error));
    }
  }

  Future<void> _syncAndFinish() async {
    final playlistLibrary = context.read<PlaylistAlbumLibraryProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await YouTubeSyncService.instance.syncFromYouTube(
        playlistLibrary,
        interactive: true,
      );
      if (!mounted) return;
      final count = playlistLibrary.importedYouTubePlaylists.length;
      AppSnackBar.showSuccess(
        context,
        'Connected to YouTube Music. Imported $count playlists.',
      );
      await _finish(connected: true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = YouTubeSyncService.describeAuthError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
                'Connect YouTube Music',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Google blocks account sign-in inside embedded browsers, which '
                'can show a “suspicious origin” warning. Sign in to YouTube '
                'Music in your regular browser, then paste its cookie export '
                'into MusiX. The export stays on this device.',
                style: ImmersiveTokens.body.copyWith(
                  color: ImmersiveTokens.textSecondary,
                  height: 1.5,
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
              ],
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _openBrowser,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_browser_rounded),
                  label: const Text('Open YouTube Music in browser'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pasteCookies,
                  icon: const Icon(Icons.cookie_outlined),
                  label: const Text('Paste browser cookies'),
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
