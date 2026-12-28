import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/spotify_auth_service.dart';

class SpotifyCookiesScreen extends StatefulWidget {
  const SpotifyCookiesScreen({super.key});

  @override
  State<SpotifyCookiesScreen> createState() => _SpotifyCookiesScreenState();
}

class _SpotifyCookiesScreenState extends State<SpotifyCookiesScreen> {
  final _controller = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveCookies() async {
    if (SpotifyAuthService.extractSpDcCookie(_controller.text) == null) {
      setState(() {
        _error =
            'No Spotify sp_dc cookie found. Paste a Spotify Cookie header, '
            'cookies.txt, or JSON export.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await SpotifyAuthService.instance.connectWithCookie(_controller.text);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = SpotifyAuthService.describeError(error);
      });
    }
  }

  Future<void> _openSpotify() async {
    final opened = await launchUrl(
      Uri.parse('https://open.spotify.com/'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      setState(() => _error = 'Could not open Spotify in your browser.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Spotify browser cookies'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Paste a Spotify Cookie header, Netscape cookies.txt, or JSON '
              'export from a browser signed in to Spotify. MusiX extracts and '
              'stores only the sp_dc session cookie in encrypted device '
              'storage.',
              style: ImmersiveTokens.body.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ImmersiveLiquidGlass(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _controller,
                    obscureText: _obscure,
                    maxLines: _obscure ? 1 : 8,
                    minLines: _obscure ? 1 : 4,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: ImmersiveTokens.caption.copyWith(
                      fontFamily: 'monospace',
                    ),
                    decoration: InputDecoration(
                      hintText:
                          'Cookie: sp_dc=...\n'
                          'or paste a Spotify cookies.txt / JSON export',
                      hintStyle: ImmersiveTokens.caption.copyWith(
                        color: ImmersiveTokens.textTertiary,
                      ),
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Show cookies' : 'Hide cookies',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _saveCookies,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_rounded),
                      label: Text(_saving ? 'Checking...' : 'Save cookies'),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Export the cookies locally from a browser already signed in to '
              'Spotify, then paste the full export here. Cookie exports grant '
              'account access: never share them. If a cookie was exposed, sign '
              'out everywhere in Spotify and reconnect with a new session.',
              style: ImmersiveTokens.caption.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _openSpotify,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Open Spotify in browser'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
