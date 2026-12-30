import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/services/spotify_auth_service.dart';
import '../../../../core/services/spotify_sync_service.dart';
import '../../../playlists/data/providers/playlist_album_library_provider.dart';

class SpotifyCookiesScreen extends StatefulWidget {
  const SpotifyCookiesScreen({super.key});

  @override
  State<SpotifyCookiesScreen> createState() => _SpotifyCookiesScreenState();
}

class _SpotifyCookiesScreenState extends State<SpotifyCookiesScreen> {
  final _controller = TextEditingController();
  bool _obscure = false;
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
      final library = context.read<PlaylistAlbumLibraryProvider>();
      await SpotifySyncService.instance.sync(library, interactive: true);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Paste Spotify cookies'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Paste a Spotify browser export. Cookie headers, JSON, and '
              'Netscape cookies.txt are supported.',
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
                    minLines: _obscure ? 1 : 5,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: ImmersiveTokens.caption.copyWith(
                      fontFamily: 'monospace',
                    ),
                    decoration: InputDecoration(
                      hintText: 'Paste cookie export here',
                      hintStyle: ImmersiveTokens.caption.copyWith(
                        color: ImmersiveTokens.textTertiary,
                      ),
                      filled: true,
                      fillColor: ImmersiveTokens.raisedSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: ImmersiveTokens.separator,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: ImmersiveTokens.separator,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Colors.white),
                      ),
                      contentPadding: const EdgeInsets.all(14),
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
              'Only the sp_dc session cookie is stored encrypted on this '
              'device. Don’t share your cookie export.',
              style: ImmersiveTokens.caption.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
