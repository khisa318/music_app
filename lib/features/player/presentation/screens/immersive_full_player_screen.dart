import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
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
import '../widgets/player_components.dart' show LocalArtwork;
import '../widgets/player_controls.dart';
import '../widgets/queued_bottomsheet.dart';
import '../widgets/sleep_timer_bottomsheet.dart';
import '../widgets/volume_bottomsheet.dart';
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

class _ImmersiveFullPlayerScreenState extends State<ImmersiveFullPlayerScreen> {
  late PlayerProvider _playerProvider;
  late QueueProvider _queueProvider;
  late PlayerService _playerService;
  double _dragOffset = 0;
  double _dragVelocity = 0;
  _PlayerPanel _panel = _PlayerPanel.none;
  final GlobalKey _artistKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _playerProvider = Provider.of<PlayerProvider>(context, listen: false);
    _queueProvider = Provider.of<QueueProvider>(context, listen: false);
    _playerService = _playerProvider.playerService;
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final queue = context.watch<QueueProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ValueListenableBuilder<List<Color>>(
      valueListenable: _playerService.backgroundPaletteNotifier,
      builder: (context, palette, child) {
        final artworkColor = palette.isNotEmpty ? palette.first : Colors.black;
        final accent = ColorScheme.fromSeed(
          seedColor: artworkColor,
          brightness: Brightness.dark,
        ).primary;
        final gradientColors = palette.length >= 3
            ? palette
            : [...palette, ...List.filled(3 - palette.length, Colors.black)];
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: gradientColors,
                    stops: const [0.0, 0.52, 1.0],
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.5, -0.7),
                    radius: 1.1,
                    colors: [
                      artworkColor.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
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
                    final velocity = details.primaryVelocity ?? _dragVelocity;
                    final shouldDismiss = _dragOffset > 120 || velocity > 900;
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
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeInOut,
                          alignment: Alignment.topCenter,
                          child: _panel == _PlayerPanel.none
                              ? Column(
                                  key: const ValueKey('player-top-chrome'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(height: 8),
                                    _buildDismissStrip(),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: _buildTopBar(
                                        context,
                                        accent,
                                        player,
                                      ),
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey('panel-top-chrome-hidden'),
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
    Color accent,
    PlayerProvider player,
  ) {
    final playlistName = player.playlistName?.trim();
    final title =
        playlistName == null ||
            playlistName.toLowerCase().contains('personalized')
        ? 'NOW PLAYING'
        : playlistName.toUpperCase();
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
                title,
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
      borderRadius: BorderRadius.circular(24),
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
      padding: EdgeInsetsDirectional.fromSTEB(
        showPanel ? 0 : 20,
        8,
        showPanel ? 0 : 20,
        5,
      ),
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
          if (!showPanel) _buildSongInfo(player),
          if (!showPanel) const SizedBox(height: 14),
          if (showPanel)
            Expanded(
              child: Padding(
                padding: EdgeInsets.zero,
                child: _buildPanel(context),
              ),
            ),
          if (!showPanel) const Spacer(),
          PlayerControls.buildProgressBar(
            context: context,
            isDarkMode: true,
            accentColor: accent,
            playerService: _playerService,
          ),
          const SizedBox(height: 12),
          _buildTransport(accent, queue),
          const SizedBox(height: 12),
          _buildActionRow(accent, showVolume: false),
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
      padding: const EdgeInsetsDirectional.fromSTEB(24, 12, 24, 20),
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
                if (!showPanel) ...[
                  const SizedBox(height: 24),
                  _buildSongInfo(player),
                  const SizedBox(height: 14),
                ],
                if (showPanel)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.zero,
                      child: _buildPanel(context),
                    ),
                  ),
                PlayerControls.buildProgressBar(
                  context: context,
                  isDarkMode: true,
                  accentColor: accent,
                  playerService: _playerService,
                ),
                const SizedBox(height: 16),
                _buildTransport(accent, queue),
                _buildVolumeRow(context, accent),
                const SizedBox(height: 10),
                _buildActionRow(accent),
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
    final localId = int.tryParse(local?['id']?.toString() ?? '');
    final Widget art;
    if (thumbnail.isNotEmpty &&
        !thumbnail.startsWith('http') &&
        !thumbnail.startsWith('assets/')) {
      String path = thumbnail;
      if (path.startsWith('file://')) {
        try {
          path = Uri.parse(path).toFilePath();
        } catch (_) {
          path = path.replaceFirst('file://', '');
        }
      }
      art = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, error, stackTrace) => _artPlaceholder(size),
        ),
      );
    } else if (localId != null) {
      art = LocalArtwork(localSongId: localId, fallback: _artPlaceholder(size));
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
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
      ),
      child: const Icon(
        Icons.music_note_rounded,
        color: Colors.white70,
        size: 72,
      ),
    );
  }

  Widget _buildSongInfo(PlayerProvider player) {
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
      ],
    );
  }

  Widget _buildTransport(Color accent, QueueProvider queue) {
    final controls = Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _transportButton(
          icon: queue.isShuffleEnabled
              ? Icons.shuffle_on_rounded
              : Icons.shuffle_rounded,
          label: 'Shuffle',
          onPressed: queue.toggleShuffle,
          iconSize: 26,
          color: queue.isShuffleEnabled ? Colors.white : Colors.white70,
        ),
        _transportButton(
          icon: Icons.skip_previous_rounded,
          label: 'Previous',
          onPressed: queue.hasPrevious ? _handlePrevious : null,
          iconSize: 38,
          color: queue.hasPrevious ? Colors.white : Colors.white24,
        ),
        PlayerControls.buildPlayPauseButton(
          context: context,
          isDarkMode: true,
          accentColor: accent,
          handlePlayPause: _handlePlayPause,
          playerService: _playerService,
          outerSize: 74,
          iconSize: 40,
          showBackground: false,
        ),
        _transportButton(
          icon: Icons.skip_next_rounded,
          label: 'Next',
          onPressed: queue.hasNext ? _handleNext : null,
          iconSize: 38,
          color: queue.hasNext ? Colors.white : Colors.white24,
        ),
        _transportButton(
          icon: queue.repeatMode == RepeatMode.one
              ? Icons.repeat_one_rounded
              : Icons.repeat_rounded,
          label: 'Repeat',
          onPressed: queue.toggleRepeat,
          iconSize: 26,
          color: queue.repeatMode != RepeatMode.off
              ? Colors.white
              : Colors.white70,
        ),
      ],
    );
    return controls;
  }

  Widget _transportButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required double iconSize,
    required Color color,
  }) {
    return SizedBox(
      width: 56,
      height: 56,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: label,
        child: Tooltip(
          message: label,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Center(
                child: Icon(icon, size: iconSize, color: color),
              ),
            ),
          ),
        ),
      ),
    );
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

  Widget _buildActionRow(Color accent, {bool showVolume = true}) {
    return Row(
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
        _actionIcon(Icons.equalizer_rounded, 'Equalizer', _openEqualizer),
        if (_playerProvider.currentLocalSong == null)
          Consumer<FavoriteSongProvider>(
            builder: (context, fav, _) {
              return IconButton(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: fav.toggleLike,
                tooltip: fav.isCurrentSongLiked ? 'Unlike' : 'Like',
                icon: Icon(
                  fav.isCurrentSongLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: fav.isCurrentSongLiked
                      ? accent
                      : Colors.white.withValues(alpha: 0.9),
                ),
              );
            },
          ),
        if (showVolume)
          _actionIcon(Icons.devices_rounded, 'Volume', _showVolumeBottomSheet),
        Consumer<DownloadProvider>(
          builder: (context, downloadProvider, _) {
            final song = _playerProvider.currentSong;
            final videoId = song?.videoId;
            final isDownloaded =
                videoId != null &&
                downloadProvider.downloadedSongs.any((s) => s['id'] == videoId);
            final isBusy =
                videoId != null &&
                (downloadProvider.preparing.contains(videoId) ||
                    downloadProvider.progressMap.containsKey(videoId));
            return IconButton(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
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
    );
  }

  Widget _buildPanel(BuildContext context) {
    if (_panel == _PlayerPanel.queue) {
      return const QueueBottomSheet(embedded: true);
    }

    return LyricsDisplay(
      positionStream: _playerService.positionStream,
      showMiniPlayer: false,
      embedded: true,
      onClose: () => setState(() => _panel = _PlayerPanel.none),
      onSeek: (p) => _playerService.seek(p),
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
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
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
