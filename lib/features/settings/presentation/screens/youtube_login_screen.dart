import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/youtube_cookie_service.dart';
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

  Future<void> _connect() async {
    if (_busy) return;
    final cookie = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _YouTubeWebViewSignInPage()),
    );
    if (cookie == null || !mounted) return;
    await _finishWithCookie(cookie);
  }

  Future<void> _pasteCookies() async {
    if (_busy) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const YouTubeCookiesScreen()),
    );
    if (!mounted) return;
    if (!await YouTubeSyncService.instance.isConnected) return;
    await _syncAndFinish();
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = YouTubeSyncService.describeAuthError(e);
        _busy = false;
      });
    }
  }

  Future<void> _finishWithCookie(String cookie) async {
    final playlistLibrary = context.read<PlaylistAlbumLibraryProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await YouTubeSyncService.instance.connectWithCookie(cookie);
      await YouTubeSyncService.instance.syncFromYouTube(
        playlistLibrary,
        interactive: true,
      );
      if (!mounted) return;
      final count = playlistLibrary.importedYouTubePlaylists.length;
      AppSnackBar.showSuccess(
        context,
        'Connected as ${info.email ?? info.displayName ?? 'YouTube'}. '
        'Imported $count playlists.',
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
                'Sign in with your Google account in the in-app browser to sync '
                'your YouTube playlists with MusiX. Changes you make here can '
                'mirror to YouTube when connected.',
                style: ImmersiveTokens.body.copyWith(
                  color: ImmersiveTokens.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'MusiX uses your YouTube Music session cookies on this device '
                'to sign requests (SAPISIDHASH), like BitChord. No Google Cloud '
                'OAuth project or client secret is required; cookies are stored '
                'encrypted and sent only to Google endpoints.',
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
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pasteCookies,
                  icon: const Icon(Icons.cookie_outlined),
                  label: const Text('Paste browser cookies instead'),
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

class _YouTubeWebViewSignInPage extends StatefulWidget {
  const _YouTubeWebViewSignInPage();

  @override
  State<_YouTubeWebViewSignInPage> createState() =>
      _YouTubeWebViewSignInPageState();
}

class _YouTubeWebViewSignInPageState extends State<_YouTubeWebViewSignInPage> {
  static const String _signInUrl =
      'https://accounts.google.com/ServiceLogin?ltmpl=music&service=youtube'
      '&prompt=select_account&continue=https%3A%2F%2Fmusic.youtube.com%2F';
  static const String _chromeUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36';

  bool _loading = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_clearWebCookies());
  }

  Future<void> _clearWebCookies() async {
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}
  }

  Future<void> _maybeCapture(InAppWebViewController controller) async {
    if (_capturing) return;
    final url = await controller.getUrl();
    final host = url?.host ?? '';
    if (host != 'music.youtube.com') return;

    try {
      final cookies = await CookieManager.instance().getCookies(
        url: WebUri(YouTubeCookieService.musicOrigin),
        webViewController: controller,
      );
      final header = cookies
          .map((cookie) => '${cookie.name}=${cookie.value}')
          .join('; ');
      if (!YouTubeCookieService.hasApiSid(header)) return;
      _capturing = true;
      if (!mounted) return;
      Navigator.pop(context, YouTubeCookieService.normalize(header));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not read the YouTube session: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Sign in to Google'),
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            Expanded(
              child: InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(_signInUrl)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  thirdPartyCookiesEnabled: true,
                  userAgent: _chromeUserAgent,
                ),
                onLoadStart: (controller, url) {
                  if (mounted) setState(() => _loading = true);
                },
                onLoadStop: (controller, url) async {
                  if (mounted) setState(() => _loading = false);
                  await _maybeCapture(controller);
                },
                onReceivedError: (controller, request, error) {
                  if (error.type == WebResourceErrorType.CONNECTION_ABORTED) {
                    return;
                  }
                  if (mounted) {
                    setState(
                      () => _error =
                          'Sign-in page failed to load. Check your connection '
                          'or paste browser cookies instead.',
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
