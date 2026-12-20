import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:liquidum/liquidum.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/immersive/immersive_glass.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_palette.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/download_provider.dart';
import '../../../../core/providers/favorite_song_provider.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/providers/queued_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/services/player_service.dart';
import '../../../../core/utils/content_router.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../../shared/components/marquee_text.dart';
import '../../../../shared/components/player_more_song_bottomsheet.dart';
import '../../../equalizer/presentation/screens/equalizer_screen.dart';
import '../widgets/lyrics_display.dart';
import '../widgets/player_controls.dart';
import '../widgets/queued_bottomsheet.dart';
import '../widgets/sleep_timer_bottomsheet.dart';
import '../widgets/video_mode_dialog.dart';
import '../widgets/volume_bottomsheet.dart';
import '../widgets/youtube_video_player.dart';
import 'package:music_app/core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;

enum _PlayerPanel { none, lyrics, queue }

class ImmersiveFullPlayerScreen extends StatefulWidget {
  const ImmersiveFullPlayerScreen({super.key, required this.onMinimize});

  final VoidCallback onMinimize;

  @override
  State<ImmersiveFullPlayerScreen> createState() =>
      _ImmersiveFullPlayerScreenState();
}

class _ImmersiveFullPlayerScreenState extends State<ImmersiveFullPlayerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bgController;
  late PlayerProvider _playerProvider;
  late QueueProvider _queueProvider;
  late PlayerService _playerService;
  double _dragOffset = 0;
  double _dragVelocity = 0;
  bool _isVideoMode = false;
  bool _hasShownVideoDialog = false;
  _PlayerPanel _panel = _PlayerPanel.none;
  final GlobalKey _artistKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat(reverse: true);
    _playerProvider = Provider.of<PlayerProvider>(context, listen: false);
    _queueProvider = Provider.of<QueueProvider>(context, listen: false);
    _playerService = _playerProvider.playerService;
    _playerService.backgroundColorNotifier.addListener(_syncArtworkAccent);
    _syncArtworkAccent();
  }

  void _syncArtworkAccent() {
    if (!mounted) return;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!settings.artworkAccentEnabled || settings.adaptiveColorEnabled) return;
    settings.artworkAccent = _playerService.backgroundColorNotifier.value;
  }

  @override
  void dispose() {
    _playerService.backgroundColorNotifier.removeListener(_syncArtworkAccent);
    _bgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final player = context.watch<PlayerProvider>();
    final queue = context.watch<QueueProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentTarget = ImmersivePalette.resolve(
      userAccent: settings.accentColor,
      artworkAccent: settings.artworkAccent,
      artworkAccentEnabled: settings.artworkAccentEnabled,
      adaptiveColorEnabled: settings.adaptiveColorEnabled,
    );
    final reduceEffects = settings.reduceEffectsEnabled;
    if (reduceEffects && _bgController.isAnimating) {
      _bgController.stop();
    } else if (!reduceEffects && !_bgController.isAnimating) {
      _bgController.repeat(reverse: true);
    }

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: accentTarget),
      duration: Duration(milliseconds: reduceEffects ? 0 : 600),
      curve: Curves.easeOutCubic,
      builder: (context, accentValue, _) {
        final accent = accentValue ?? accentTarget;
        return AnimatedBuilder(
          animation: _bgController,
          builder: (context, _) {
            final t = reduceEffects ? 0.35 : _bgController.value;
            return Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  _buildBackdrop(accent, t, player),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.18),
                            Colors.black.withValues(alpha: 0.45),
                            Colors.black.withValues(alpha: 0.82),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    child: GestureDetector(
                      onVerticalDragUpdate: (d) {
                        _dragVelocity = d.primaryDelta ?? _dragVelocity;
                        setState(
                          () => _dragOffset = (_dragOffset + d.delta.dy).clamp(
                            0.0,
                            260.0,
                          ),
                        );
                      },
                      onVerticalDragEnd: (details) {
                        final velocity =
                            details.primaryVelocity ?? _dragVelocity;
                        final shouldDismiss =
                            _dragOffset > 120 || velocity > 900;
                        if (shouldDismiss) {
                          widget.onMinimize();
                        }
                        setState(() {
                          _dragOffset = 0;
                          _dragVelocity = 0;
                        });
                      },
                      child: Transform.translate(
                        offset: Offset(0, _dragOffset),
                        child: Column(
                          children: [
                            const SizedBox(height: 8),
                            _buildDismissStrip(),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: _buildTopBar(
                                context,
                                isDark,
                                accent,
                                player,
                              ),
                            ),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final wide = constraints.maxWidth > 900;
                                  final content = wide
                                      ? _buildWideContent(
                                          context,
                                          isDark,
                                          accent,
                                          player,
                                          queue,
                                          constraints,
                                        )
                                      : _buildNarrowContent(
                                          context,
                                          isDark,
                                          accent,
                                          player,
                                          queue,
                                          constraints,
                                        );
                                  return AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    child: content,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBackdrop(Color accent, double t, PlayerProvider player) {
    final thumb = player.currentSong?.thumbnails.isNotEmpty == true
        ? player.currentSong!.thumbnails.last.url
        : (player.currentLocalSong?['thumbnail']?.toString() ?? '');
    return Stack(
      fit: StackFit.expand,
      children: [
        if (thumb.isNotEmpty && thumb.startsWith('http'))
          Opacity(
            opacity: 0.28,
            child: CachedNetworkImage(
              imageUrl: thumb,
              fit: BoxFit.cover,
              errorWidget: (_, error, stackTrace) => const SizedBox.shrink(),
            ),
          ),
        Container(color: Colors.black.withValues(alpha: 0.35)),
        _blob(
          Alignment(-0.8 + (t * 0.5), -0.7 + (t * 0.25)),
          accent.withValues(alpha: 0.42),
          320,
        ),
        _blob(
          Alignment(0.9 - (t * 0.35), -0.2 + (t * 0.2)),
          accent.withValues(alpha: 0.24),
          260,
        ),
        _blob(
          Alignment(-0.2 + (t * 0.2), 0.85 - (t * 0.3)),
          const Color(0xFF6B4DFF).withValues(alpha: 0.18),
          300,
        ),
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
          child: const SizedBox.expand(),
        ),
      ],
    );
  }

  Widget _blob(Alignment alignment, Color color, double size) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }

  Widget _buildDismissStrip() {
    return Center(
      child: Container(
        width: 32,
        height: 5,
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    bool isDark,
    Color accent,
    PlayerProvider player,
  ) {
    final isLocal = player.currentLocalSong != null;
    return Row(
      children: [
        _playerChromeButton(
          context,
          IconButton(
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Colors.white,
            ),
            onPressed: widget.onMinimize,
            tooltip: 'Minimize',
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                (player.playlistName ?? 'NOW PLAYING').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
        if (!isLocal)
          _playerChromeButton(
            context,
            IconButton(
              icon: Icon(
                _isVideoMode
                    ? Icons.music_note_rounded
                    : Icons.ondemand_video_rounded,
                color: Colors.white,
              ),
              onPressed: _toggleVideoMode,
              tooltip: _isVideoMode ? 'Audio mode' : 'Video mode',
            ),
          ),
        _playerChromeButton(
          context,
          IconButton(
            icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
            onPressed: _showMoreSheet,
            tooltip: 'More',
          ),
        ),
      ],
    );
  }

  Widget _playerChromeButton(BuildContext context, Widget button) {
    final platform = Theme.of(context).platform;
    final isMobile =
        !kIsWeb &&
        MediaQuery.sizeOf(context).width < 600 &&
        (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
    if (!isMobile) return button;

    return ImmersiveLiquidGlass(
      reduceEffects: context.watch<SettingsProvider>().reduceEffectsEnabled,
      borderRadius: BorderRadius.circular(24),
      tint: Colors.white.withValues(alpha: 0.1),
      interactive: true,
      child: SizedBox(width: 48, height: 48, child: button),
    );
  }

  Widget _buildNarrowContent(
    BuildContext context,
    bool isDark,
    Color accent,
    PlayerProvider player,
    QueueProvider queue,
    BoxConstraints constraints,
  ) {
    final showPanel = _panel != _PlayerPanel.none;
    return Padding(
      key: const ValueKey('narrow-player'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeOutCubic,
            child: showPanel
                ? const SizedBox.shrink(key: ValueKey('panel-header-hidden'))
                : SizedBox(
                    key: const ValueKey('artwork-area'),
                    height: (constraints.maxHeight * 0.42).clamp(220.0, 420.0),
                    child: Center(
                      child: _buildArtwork(
                        context,
                        accent,
                        player,
                        constraints.maxWidth - 40,
                      ),
                    ),
                  ),
          ),
          if (!showPanel) const SizedBox(height: 14),
          if (!showPanel) _buildSongInfo(context, accent, player),
          if (!showPanel) const SizedBox(height: 14),
          if (showPanel)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildPanel(
                  context,
                  accent,
                  showLyricsMiniPlayer: false,
                ),
              ),
            ),
          PlayerControls.buildProgressBar(
            context: context,
            isDarkMode: true,
            accentColor: accent,
            playerService: _playerService,
          ),
          const SizedBox(height: 10),
          _buildTransport(accent, queue),
          const SizedBox(height: 8),
          _buildActionRow(context, accent, showVolume: false),
        ],
      ),
    );
  }

  Widget _buildWideContent(
    BuildContext context,
    bool isDark,
    Color accent,
    PlayerProvider player,
    QueueProvider queue,
    BoxConstraints constraints,
  ) {
    final showPanel = _panel != _PlayerPanel.none;
    return Padding(
      key: const ValueKey('wide-player'),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: showPanel
                    ? SizedBox(
                        key: const ValueKey('wide-mini-artwork'),
                        width: 220,
                        height: 220,
                        child: _buildArtwork(context, accent, player, 220),
                      )
                    : SizedBox(
                        key: const ValueKey('wide-artwork'),
                        child: _buildArtwork(
                          context,
                          accent,
                          player,
                          (constraints.maxWidth * 0.38).clamp(260.0, 520.0),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 28),
          Expanded(
            flex: 5,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (showPanel)
                  _buildMiniHeader(context, accent, player)
                else ...[
                  const SizedBox(height: 24),
                  _buildSongInfo(context, accent, player),
                ],
                const SizedBox(height: 14),
                if (showPanel)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildPanel(
                        context,
                        accent,
                        showLyricsMiniPlayer: true,
                      ),
                    ),
                  ),
                PlayerControls.buildProgressBar(
                  context: context,
                  isDarkMode: true,
                  accentColor: accent,
                  playerService: _playerService,
                ),
                const SizedBox(height: 14),
                _buildTransport(accent, queue),
                const SizedBox(height: 14),
                _buildVolumeRow(context, accent),
                const SizedBox(height: 10),
                _buildActionRow(context, accent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArtwork(
    BuildContext context,
    Color accent,
    PlayerProvider player,
    double maxWidth,
  ) {
    final song = player.currentSong;
    final local = player.currentLocalSong;
    final size = maxWidth.clamp(220.0, 420.0);
    final thumbnail = song?.thumbnails.isNotEmpty == true
        ? song!.thumbnails.last.url
        : (local?['thumbnail']?.toString() ?? '');
    final videoId = song?.videoId;
    Widget art;
    if (_isVideoMode && videoId != null && videoId.isNotEmpty) {
      art = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: size,
          height: size,
          child: VideoPlayerWidget(
            key: ValueKey(videoId),
            videoId: videoId,
            onReady: () {},
            hideAppBar: false,
            onFullScreenChange: () {},
          ),
        ),
      );
    } else if (thumbnail.startsWith('http')) {
      art = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(
          imageUrl: thumbnail,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (_, url) => _artPlaceholder(size),
          errorWidget: (_, error, stackTrace) => _artPlaceholder(size),
        ),
      );
    } else {
      art = _artPlaceholder(size);
    }

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -250) _handleNext();
        if (v > 250) _handlePrevious();
      },
      child: StreamBuilder<PlayerState>(
        stream: _playerService.playerStateStream,
        builder: (context, snapshot) {
          final playing = snapshot.data?.playing ?? _playerService.isPlaying;
          return AnimatedScale(
            scale: playing ? 1.0 : 0.96,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 50,
                    spreadRadius: 2,
                    offset: const Offset(0, 18),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 30,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: art,
            ),
          );
        },
      ),
    );
  }

  Widget _artPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: const LinearGradient(
          colors: [Color(0xFF2B2D3A), Color(0xFF15161D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Icon(
        Icons.music_note_rounded,
        color: Colors.white70,
        size: 72,
      ),
    );
  }

  Widget _buildSongInfo(
    BuildContext context,
    Color accent,
    PlayerProvider player,
  ) {
    final title = player.currentTitle;
    final artist = player.currentArtist;
    final isLocal = player.currentLocalSong != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MarqueeText(
                text: title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                key: _artistKey,
                onTap: isLocal ? null : _handleArtistTap,
                child: MarqueeText(
                  text: artist,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!isLocal)
          Consumer<FavoriteSongProvider>(
            builder: (context, fav, _) {
              return IconButton(
                onPressed: fav.toggleLike,
                icon: Icon(
                  fav.isCurrentSongLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: fav.isCurrentSongLiked ? accent : Colors.white,
                  size: 30,
                ),
              );
            },
          ),
        IconButton(
          onPressed: _openEqualizer,
          icon: Icon(
            Icons.equalizer_rounded,
            color: Colors.white.withValues(alpha: 0.9),
          ),
        ),
      ],
    );
  }

  Widget _buildTransport(Color accent, QueueProvider queue) {
    final platform = Theme.of(context).platform;
    final settings = context.watch<SettingsProvider>();
    final useLiquidGlass =
        !kIsWeb &&
        MediaQuery.sizeOf(context).width < 600 &&
        (platform == TargetPlatform.android ||
            platform == TargetPlatform.iOS) &&
        !settings.reduceEffectsEnabled;

    Widget glassButton(Widget button, {required bool interactive}) {
      if (!useLiquidGlass) return button;
      return Glass(
        radius: 24,
        tint: Colors.white.withValues(alpha: 0.1),
        brightness: Brightness.dark,
        interactive: interactive,
        child: button,
      );
    }

    final controls = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        glassButton(
          IconButton(
            iconSize: 28,
            color: Colors.white70,
            onPressed: () => queue.toggleShuffle(),
            icon: Icon(
              Icons.shuffle_rounded,
              color: queue.isShuffleEnabled ? accent : Colors.white70,
            ),
          ),
          interactive: true,
        ),
        glassButton(
          IconButton(
            iconSize: 38,
            color: queue.hasPrevious ? Colors.white : Colors.white24,
            onPressed: queue.hasPrevious ? _handlePrevious : null,
            icon: const Icon(Icons.skip_previous_rounded),
          ),
          interactive: queue.hasPrevious,
        ),
        const SizedBox(width: 8),
        PlayerControls.buildPlayPauseButton(
          isDarkMode: true,
          accentColor: accent,
          handlePlayPause: _handlePlayPause,
          playerService: _playerService,
          outerSize: 74,
          iconSize: 40,
        ),
        const SizedBox(width: 8),
        glassButton(
          IconButton(
            iconSize: 38,
            color: queue.hasNext ? Colors.white : Colors.white24,
            onPressed: queue.hasNext ? _handleNext : null,
            icon: const Icon(Icons.skip_next_rounded),
          ),
          interactive: queue.hasNext,
        ),
        glassButton(
          IconButton(
            iconSize: 28,
            color: queue.repeatMode != RepeatMode.off ? accent : Colors.white70,
            onPressed: () => queue.toggleRepeat(),
            icon: Icon(
              queue.repeatMode == RepeatMode.one
                  ? Icons.repeat_one_rounded
                  : Icons.repeat_rounded,
            ),
          ),
          interactive: true,
        ),
      ],
    );
    return useLiquidGlass
        ? GlassGroup(brightness: Brightness.dark, child: controls)
        : controls;
  }

  Widget _buildVolumeRow(BuildContext context, Color accent) {
    return Row(
      children: [
        Icon(
          Icons.volume_down_rounded,
          color: Colors.white.withValues(alpha: 0.7),
          size: 20,
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              activeTrackColor: accent,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: _playerService.volume.clamp(0.0, 1.5),
              max: 1.5,
              onChanged: (v) {
                _playerService.setVolume(v);
                Provider.of<SettingsProvider>(
                  context,
                  listen: false,
                ).volumeLevel = v;
                setState(() {});
              },
            ),
          ),
        ),
        Icon(
          Icons.volume_up_rounded,
          color: Colors.white.withValues(alpha: 0.7),
          size: 20,
        ),
      ],
    );
  }

  Widget _buildActionRow(
    BuildContext context,
    Color accent, {
    bool showVolume = true,
  }) {
    return ImmersiveLiquidGlass(
      reduceEffects: context.watch<SettingsProvider>().reduceEffectsEnabled,
      borderRadius: BorderRadius.circular(20),
      tint: Colors.white.withValues(alpha: 0.12),
      interactive: true,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _actionIcon(
            Icons.bedtime_outlined,
            'Sleep timer',
            _showSleepTimerBottomSheet,
          ),
          _actionIcon(
            _panel == _PlayerPanel.lyrics
                ? Icons.lyrics_rounded
                : Icons.lyrics_outlined,
            'Lyrics',
            _toggleLyricsPanel,
            active: _panel == _PlayerPanel.lyrics,
            accent: accent,
          ),
          _actionIcon(
            Icons.queue_music_rounded,
            'Queue',
            _toggleQueuePanel,
            active: _panel == _PlayerPanel.queue,
            accent: accent,
          ),
          if (showVolume)
            _actionIcon(
              Icons.devices_rounded,
              'Volume',
              _showVolumeBottomSheet,
            ),
          Consumer<DownloadProvider>(
            builder: (context, downloadProvider, _) {
              final song = _playerProvider.currentSong;
              final videoId = song?.videoId;
              final isDownloaded =
                  videoId != null &&
                  downloadProvider.downloadedSongs.any(
                    (s) => s['id'] == videoId,
                  );
              final isBusy =
                  videoId != null &&
                  (downloadProvider.preparing.contains(videoId) ||
                      downloadProvider.progressMap.containsKey(videoId));
              return IconButton(
                onPressed: (videoId == null || isDownloaded || isBusy)
                    ? null
                    : () => downloadProvider.downloadSong(song!),
                icon: Icon(
                  isDownloaded
                      ? Icons.download_done_rounded
                      : Icons.download_rounded,
                  color: isDownloaded
                      ? accent
                      : Colors.white.withValues(
                          alpha: (videoId == null || isBusy) ? 0.35 : 0.9,
                        ),
                ),
                tooltip: 'Download',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMiniHeader(
    BuildContext context,
    Color accent,
    PlayerProvider player,
  ) {
    final thumb = player.currentSong?.thumbnails.isNotEmpty == true
        ? player.currentSong!.thumbnails.last.url
        : (player.currentLocalSong?['thumbnail']?.toString() ?? '');
    return Container(
      key: const ValueKey('mini-header'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ImmersiveTokens.glassEdge),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: thumb.startsWith('http')
                ? CachedNetworkImage(
                    imageUrl: thumb,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorWidget: (_, error, stackTrace) => _artPlaceholder(60),
                  )
                : _artPlaceholder(60),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  player.currentTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  player.currentArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.68),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          _playerChromeButton(
            context,
            IconButton(
              onPressed: () => setState(() => _panel = _PlayerPanel.none),
              icon: const Icon(Icons.close_rounded, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel(
    BuildContext context,
    Color accent, {
    required bool showLyricsMiniPlayer,
  }) {
    return ImmersiveGlass(
      borderRadius: BorderRadius.circular(20),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: _panel == _PlayerPanel.queue
            ? const QueueBottomSheet()
            : LyricsDisplay(
                positionStream: _playerService.positionStream,
                showMiniPlayer: showLyricsMiniPlayer,
                onClose: () => setState(() => _panel = _PlayerPanel.none),
                onSeek: (p) => _playerService.seek(p),
              ),
      ),
    );
  }

  Widget _actionIcon(
    IconData icon,
    String tooltip,
    VoidCallback onPressed, {
    bool active = false,
    Color? accent,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(
        icon,
        color: active
            ? (accent ?? Colors.white)
            : Colors.white.withValues(alpha: 0.9),
      ),
      tooltip: tooltip,
    );
  }

  void _handlePlayPause() async {
    try {
      if (_playerService.isPlaying) {
        await _playerService.pause();
      } else {
        if (_playerProvider.currentSong != null ||
            _playerProvider.currentLocalSong != null) {
          await _playerService.play();
        } else if (_queueProvider.queue.isNotEmpty &&
            _queueProvider.currentIndex >= 0 &&
            _queueProvider.currentIndex < _queueProvider.queue.length) {
          await _playerService.playSong(
            _queueProvider.queue[_queueProvider.currentIndex],
          );
        } else if (_playerProvider.lastPlayedSong != null) {
          final last = _playerProvider.lastPlayedSong!;
          _queueProvider.addToQueue(last);
          _queueProvider.setCurrentIndex(_queueProvider.queue.length - 1);
          await _playerService.playSong(last);
        }
      }
    } catch (_) {
      if (mounted) AppSnackBar.showError(context, 'Error during playback');
    }
  }

  void _handleNext() async {
    if (_playerProvider.currentLocalSong != null) {
      _playerService.playNext();
      return;
    }
    final next = _queueProvider.getNextSong();
    if (next != null) await _playerService.playSong(next);
  }

  void _handlePrevious() async {
    if (_playerProvider.currentLocalSong != null) {
      _playerService.playPrevious();
      return;
    }
    final prev = _queueProvider.getPreviousSong();
    if (prev != null) await _playerService.playSong(prev);
  }

  void _handleArtistTap() {
    final song = _playerProvider.currentSong;
    if (song == null) return;
    if (song.artists.length == 1) {
      final artist = song.artists.first;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ContentRouter(
            content: ArtistDetailed(
              artistId: artist.id,
              name: artist.name,
              thumbnails: [
                ThumbnailFull(
                  url: song.thumbnails.first.url,
                  width: 0,
                  height: 0,
                ),
              ],
              type: '',
            ),
          ),
        ),
      );
      return;
    }
    final box = _artistKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final position = box.localToGlobal(Offset.zero);
    final size = box.size;
    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy - size.height,
        position.dx + size.width,
        position.dy,
      ),
      items: song.artists
          .map((a) => PopupMenuItem(value: a, child: Text(a.name)))
          .toList(),
    ).then((selected) {
      if (selected == null || !mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ContentRouter(
            content: ArtistDetailed(
              artistId: selected.id,
              name: selected.name,
              thumbnails: [
                ThumbnailFull(
                  url: song.thumbnails.first.url,
                  width: 0,
                  height: 0,
                ),
              ],
              type: '',
            ),
          ),
        ),
      );
    });
  }

  void _toggleQueuePanel() {
    setState(
      () => _panel = _panel == _PlayerPanel.queue
          ? _PlayerPanel.none
          : _PlayerPanel.queue,
    );
  }

  void _toggleLyricsPanel() {
    setState(
      () => _panel = _panel == _PlayerPanel.lyrics
          ? _PlayerPanel.none
          : _PlayerPanel.lyrics,
    );
  }

  void _toggleVideoMode() async {
    if (!_isVideoMode && _playerService.isPlaying) {
      try {
        await _playerService.pause();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _isVideoMode = !_isVideoMode;
      if (_isVideoMode && !_hasShownVideoDialog) {
        _hasShownVideoDialog = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final accent = Provider.of<SettingsProvider>(
            context,
            listen: false,
          ).accentColor;
          VideoModeDialog.show(context, accentColor: accent);
        });
      }
    });
  }

  void _showSleepTimerBottomSheet() {
    showImmersiveModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const SafeArea(child: SleepTimerBottomSheet()),
    );
  }

  void _showVolumeBottomSheet() {
    showImmersiveModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const SafeArea(child: VolumeBottomSheet()),
    );
  }

  void _openEqualizer() {
    showImmersiveModalBottomSheet(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight:
            MediaQuery.of(context).size.height * AppDimens.sheetHeightFactor,
      ),
      backgroundColor: Colors.transparent,
      builder: (context) =>
          const SafeArea(child: EqualizerScreen(openedFromPlayer: true)),
    );
  }

  void _showMoreSheet() {
    showImmersiveModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        maxHeight:
            MediaQuery.of(context).size.height * AppDimens.sheetHeightFactor,
      ),
      isScrollControlled: true,
      builder: (context) => const SafeArea(child: PlayerMoreSongBottomSheet()),
    );
  }
}
