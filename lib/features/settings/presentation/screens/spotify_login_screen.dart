import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../../core/immersive/immersive_tokens.dart';

class SpotifyLoginScreen extends StatefulWidget {
  const SpotifyLoginScreen({super.key});

  static Future<void> clearWebSession() async {
    final cookieManager = CookieManager.instance();
    for (final origin in [
      'https://open.spotify.com',
      'https://accounts.spotify.com',
      'https://www.spotify.com',
      'https://spotify.com',
    ]) {
      await cookieManager.deleteCookies(url: WebUri(origin));
    }
  }

  @override
  State<SpotifyLoginScreen> createState() => _SpotifyLoginScreenState();
}

class _SpotifyLoginScreenState extends State<SpotifyLoginScreen> {
  static const _signInUrl =
      'https://accounts.spotify.com/login?continue=https%3A%2F%2Fopen.spotify.com%2F';

  bool _loading = true;
  bool _capturing = false;
  String? _error;

  Future<void> _maybeCapture(InAppWebViewController controller) async {
    if (_capturing) return;
    final url = await controller.getUrl();
    if (url?.host != 'open.spotify.com') return;

    try {
      final cookies = await CookieManager.instance().getCookies(
        url: WebUri('https://open.spotify.com'),
        webViewController: controller,
      );
      final spDc = cookies
          .where((cookie) => cookie.name == 'sp_dc')
          .map((cookie) => cookie.value)
          .firstWhere((value) => value.trim().isNotEmpty, orElse: () => '');
      if (spDc.isEmpty) {
        if (mounted) {
          setState(
            () => _error =
                'Spotify is open, but no session was found. Sign in and wait '
                'for the library page to load.',
          );
        }
        return;
      }

      _capturing = true;
      if (mounted) Navigator.pop(context, 'sp_dc=$spDc');
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not read Spotify session: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Sign in to Spotify'),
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
                  domStorageEnabled: true,
                  thirdPartyCookiesEnabled: true,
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
                          'Spotify sign-in could not load. Check your '
                          'connection and try again.',
                    );
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Text(
                'MusiX stores your Spotify session encrypted on this device. '
                'It is used only to load your Spotify library.',
                style: ImmersiveTokens.caption.copyWith(
                  color: ImmersiveTokens.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
