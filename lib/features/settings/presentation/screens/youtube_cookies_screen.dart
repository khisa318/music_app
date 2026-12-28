import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/services/youtube_cookie_service.dart';
import '../../../../core/services/youtube_sync_service.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../widgets/settings_surface.dart';

class YouTubeCookiesScreen extends StatefulWidget {
  const YouTubeCookiesScreen({super.key});

  @override
  State<YouTubeCookiesScreen> createState() => _YouTubeCookiesScreenState();
}

class _YouTubeCookiesScreenState extends State<YouTubeCookiesScreen> {
  late final TextEditingController _controller;
  bool _obscure = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final cookie = context.read<SettingsProvider>().youtubeCookie;
    _controller = TextEditingController(
      text: cookie == null ? '' : cookie.replaceAll('; ', ';\n'),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final hasCookie = settingsProvider.youtubeCookie != null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: SettingsAppBar(
        title: 'YouTube cookies',
        icon: Icons.cookie_rounded,
        isDarkMode: true,
        accentColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimens.paddingXl),
          children: [
            Text(
              'Paste cookies from a browser signed in to YouTube Music to sign '
              'requests and sync playlists on this device. Cookies are stored '
              'encrypted in secure storage and sent only to Google endpoints. '
              'Anyone with these cookies can access your Google session, so do '
              'not share them.',
              style: ImmersiveTokens.body.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: AppDimens.spacingLg),
            ImmersiveLiquidGlass(
              padding: const EdgeInsets.all(AppDimens.paddingLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        hasCookie
                            ? Icons.check_circle_rounded
                            : Icons.cookie_outlined,
                        color: hasCookie
                            ? const Color(0xFF30D158)
                            : ImmersiveTokens.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: AppDimens.spacingSm),
                      Expanded(
                        child: Text(
                          hasCookie
                              ? 'Cookies saved on this device'
                              : 'No cookies set',
                          style: ImmersiveTokens.bodyStrong,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimens.spacingMd),
                  TextField(
                    controller: _controller,
                    obscureText: _obscure,
                    maxLines: _obscure ? 1 : 7,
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
                          'VISITOR_INFO1_LIVE=...; SID=...; HSID=...\n'
                          'or paste a Netscape cookies.txt / JSON export',
                      hintStyle: ImmersiveTokens.caption.copyWith(
                        color: ImmersiveTokens.textTertiary,
                      ),
                      filled: true,
                      fillColor: ImmersiveTokens.raisedSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ImmersiveTokens.buttonRadius,
                        ),
                        borderSide: BorderSide(
                          color: ImmersiveTokens.separator,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ImmersiveTokens.buttonRadius,
                        ),
                        borderSide: BorderSide(
                          color: ImmersiveTokens.separator,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ImmersiveTokens.buttonRadius,
                        ),
                        borderSide: const BorderSide(color: Colors.white),
                      ),
                      contentPadding: const EdgeInsets.all(AppDimens.paddingMd),
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Show cookies' : 'Hide cookies',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          color: ImmersiveTokens.textSecondary,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimens.spacingMd),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _saveCookies,
                          icon: const Icon(Icons.save_rounded),
                          label: Text(_saving ? 'Saving...' : 'Save cookies'),
                        ),
                      ),
                      if (hasCookie) ...[
                        const SizedBox(width: AppDimens.spacingSm),
                        TextButton.icon(
                          onPressed: _saving ? null : _clearCookies,
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('Clear'),
                          style: TextButton.styleFrom(
                            foregroundColor: ImmersiveTokens.destructive,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimens.spacingXl),
            Text(
              'Where to get YouTube cookies',
              style: ImmersiveTokens.headline,
            ),
            const SizedBox(height: AppDimens.spacingSm),
            ImmersiveLiquidGlass(
              padding: const EdgeInsets.all(AppDimens.paddingLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _step(
                    '1. Open https://music.youtube.com in Chrome or Edge and '
                    'sign in with your Google account.',
                  ),
                  _step(
                    '2. Install a local-only exporter such as "Get cookies.txt '
                    'LOCALLY" or "Cookie-Editor" from the Chrome Web Store, '
                    'then export cookies for music.youtube.com / .youtube.com '
                    'as Netscape cookies.txt or JSON.',
                  ),
                  _step(
                    '3. Without an extension: press F12, open Application > '
                    'Cookies > https://music.youtube.com, and copy the '
                    'name=value pairs. Or open Network, reload the page, click '
                    'a music.youtube.com request, and copy its Cookie request '
                    'header.',
                  ),
                  _step(
                    '4. Paste the whole export or header into the box above '
                    'and tap Save cookies. Cookies expire, so re-export them '
                    'when YouTube starts asking for sign-in again.',
                  ),
                  const SizedBox(height: AppDimens.spacingSm),
                  _link('Open YouTube Music', 'https://music.youtube.com/'),
                  _link(
                    'Get cookies.txt LOCALLY (Chrome Web Store)',
                    'https://chromewebstore.google.com/detail/get-cookiestxt-locally/cclelndahbckbenkjhflpdbgdldlbecc',
                  ),
                  _link(
                    'Cookie-Editor (Chrome Web Store)',
                    'https://chromewebstore.google.com/detail/cookie-editor/hlkenndednhfkekhgcdicdfddnkalmdm',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimens.spacingLg),
            Text(
              'You can also sign in inside MusiX from Settings > YouTube Music '
              'instead of pasting cookies manually. Disconnecting clears the '
              'stored session and sync state; imported playlists stay on this '
              'device.',
              style: ImmersiveTokens.caption.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _step(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimens.spacingSm),
      child: Text(
        text,
        style: ImmersiveTokens.body.copyWith(
          color: ImmersiveTokens.textSecondary,
        ),
      ),
    );
  }

  Widget _link(String label, String url) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () => _launchUrl(url),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: AppDimens.paddingXs),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new_rounded, size: 16),
            const SizedBox(width: AppDimens.spacingXs),
            Flexible(child: Text(label)),
          ],
        ),
      ),
    );
  }

  Future<void> _saveCookies() async {
    final settingsProvider = context.read<SettingsProvider>();
    final normalized = YouTubeCookieService.normalize(_controller.text);
    if (normalized == null) {
      AppSnackBar.showError(
        context,
        'No cookies found. Paste a Cookie header, cookies.txt, or JSON export.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final info = await YouTubeSyncService.instance.connectWithCookie(
        normalized,
      );
      await settingsProvider.setYouTubeCookie(normalized);
      YouTubeCookieService.applySession(info);
      if (!mounted) return;
      setState(() {
        _controller.text = normalized.replaceAll('; ', ';\n');
        _saving = false;
      });
      AppSnackBar.showSuccess(
        context,
        'YouTube session connected and cookies saved.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnackBar.showError(context, YouTubeSyncService.describeAuthError(e));
    }
  }

  Future<void> _clearCookies() async {
    final settingsProvider = context.read<SettingsProvider>();
    setState(() => _saving = true);
    await YouTubeSyncService.instance.disconnect();
    await settingsProvider.setYouTubeCookie(null);
    YouTubeCookieService.applyToYtMusicClient(null);
    if (!mounted) return;
    setState(() {
      _controller.clear();
      _saving = false;
    });
    AppSnackBar.showSuccess(context, 'YouTube cookies cleared.');
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      AppSnackBar.showError(context, 'Could not open $url');
    }
  }
}
