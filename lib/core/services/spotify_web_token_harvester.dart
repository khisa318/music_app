import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class SpotifyWebToken {
  const SpotifyWebToken({
    required this.accessToken,
    required this.expiresAt,
    required this.clientId,
  });

  final String accessToken;
  final DateTime expiresAt;
  final String clientId;
}

class SpotifyWebTokenException implements Exception {
  const SpotifyWebTokenException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SpotifyWebTokenHarvester {
  static const _timeout = Duration(seconds: 25);
  static const _playerUrl = 'https://open.spotify.com/';
  static const _allowedHosts = {'open.spotify.com', 'accounts.spotify.com'};

  Future<SpotifyWebToken> harvest(String spDc) async {
    final cookies = CookieManager.instance();
    final cookieStored = await cookies.setCookie(
      url: WebUri(_playerUrl),
      name: 'sp_dc',
      value: spDc,
      domain: '.spotify.com',
      path: '/',
      isSecure: true,
    );
    if (!cookieStored) {
      throw const SpotifyWebTokenException(
        'Could not attach the Spotify session to the player. Sign in again.',
      );
    }

    final storage = WebStorageManager.instance();
    await storage.deleteOrigin(origin: 'https://open.spotify.com');
    await storage.deleteOrigin(origin: 'https://accounts.spotify.com');

    final result = Completer<SpotifyWebToken>();
    final webView = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(_playerUrl)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        thirdPartyCookiesEnabled: true,
        useShouldOverrideUrlLoading: true,
      ),
      initialUserScripts: UnmodifiableListView([
        UserScript(
          source: _tokenHook,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: false,
        ),
      ]),
      onWebViewCreated: (controller) {
        controller.addJavaScriptHandler(
          handlerName: 'spotifyToken',
          callback: (arguments) async {
            if (result.isCompleted || arguments.isEmpty) return null;
            final currentUrl = await controller.getUrl();
            if (!_isSpotifyUrl(currentUrl)) return null;
            try {
              final payload = arguments.first;
              final data = payload is String ? jsonDecode(payload) : payload;
              if (data is! Map) {
                throw const SpotifyWebTokenException(
                  'Spotify returned an invalid session response.',
                );
              }
              final token = data['accessToken'];
              if (token is! String || token.isEmpty) return null;
              if (data['isAnonymous'] == true ||
                  data['isAnonymous']?.toString().toLowerCase() == 'true') {
                return null;
              }

              final expiration = data['accessTokenExpirationTimestampMs'];
              final expirationMs = expiration is num
                  ? expiration.toInt()
                  : int.tryParse('$expiration');
              final expiresAt = expirationMs == null
                  ? DateTime.now().add(const Duration(hours: 1))
                  : DateTime.fromMillisecondsSinceEpoch(expirationMs);
              if (!expiresAt.isAfter(DateTime.now())) return null;

              final clientId = data['clientId'];
              if (clientId is! String || clientId.isEmpty) {
                throw const SpotifyWebTokenException(
                  'Spotify did not return the web player client ID.',
                );
              }
              result.complete(
                SpotifyWebToken(
                  accessToken: token,
                  expiresAt: expiresAt,
                  clientId: clientId,
                ),
              );
            } on FormatException {
              result.completeError(
                const SpotifyWebTokenException(
                  'Spotify returned an invalid session response.',
                ),
              );
            } on SpotifyWebTokenException catch (error) {
              result.completeError(error);
            }
            return null;
          },
        );
      },
      onLoadStart: (controller, url) async {
        await controller.evaluateJavascript(source: _tokenHook);
      },
      onLoadStop: (controller, url) async {
        await controller.evaluateJavascript(source: _tokenHook);
      },
      shouldOverrideUrlLoading: (controller, action) async {
        return _isSpotifyUrl(action.request.url)
            ? NavigationActionPolicy.ALLOW
            : NavigationActionPolicy.CANCEL;
      },
    );

    try {
      await webView.run();
      return await result.future.timeout(_timeout);
    } on TimeoutException {
      throw const SpotifyWebTokenException(
        'Spotify could not mint a library session. Sign in again and retry.',
      );
    } finally {
      await webView.dispose();
    }
  }

  static bool _isSpotifyUrl(WebUri? url) {
    final host = url?.host.toLowerCase();
    return host != null &&
        (_allowedHosts.contains(host) || host.endsWith('.spotify.com'));
  }

  static const _tokenHook = r'''
(function () {
  if (window.__musixSpotifyTokenHook) return;
  window.__musixSpotifyTokenHook = true;
  var report = function (body) {
    try {
      var bridge = window.flutter_inappwebview;
      if (bridge && typeof bridge.callHandler === 'function') {
        bridge.callHandler('spotifyToken', body);
      }
    } catch (e) {}
  };
  var isToken = function (url) {
    try { return String(url).indexOf('/api/token') !== -1; }
    catch (e) { return false; }
  };
  var originalFetch = window.fetch;
  if (originalFetch) {
    window.fetch = function (input, init) {
      var url = input && input.url ? input.url : input;
      var response = originalFetch.apply(this, arguments);
      if (isToken(url)) {
        response.then(function (res) {
          res.clone().text().then(report).catch(function () {});
        }).catch(function () {});
      }
      return response;
    };
  }
  var originalOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function (method, url) {
    this.__musixSpotifyUrl = url;
    return originalOpen.apply(this, arguments);
  };
  var originalSend = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.send = function () {
    var xhr = this;
    xhr.addEventListener('load', function () {
      if (isToken(xhr.__musixSpotifyUrl)) report(xhr.responseText);
    });
    return originalSend.apply(this, arguments);
  };
})();
''';
}
