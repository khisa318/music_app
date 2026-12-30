import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../player/presentation/widgets/queued_bottomsheet.dart';
import '../../data/providers/podcast_provider.dart';
import 'podcast_widgets.dart';
import 'package:music_app/core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;

void _showQueue(BuildContext context) {
  showImmersiveModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const SafeArea(child: QueueBottomSheet()),
  );
}

class PodcastPlayerSheet extends StatelessWidget {
  const PodcastPlayerSheet({super.key});

  static Future<void> show(BuildContext context) async {
    final podcast = context.read<PodcastProvider>();

    // Hide the shell's mini player for as long as the sheet is on screen:
    // both sit at the bottom, and stacking them hides the sheet's controls.
    podcast.setPlayerSheetOpen(true);
    try {
      await showImmersiveModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        enableDrag: true,
        builder: (_) => const PodcastPlayerSheet(),
      );
    } finally {
      podcast.setPlayerSheetOpen(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<PodcastProvider, PlayerProvider>(
      builder: (context, podcast, player, _) {
        final episode = podcast.currentEpisode;
        if (episode == null) {
          return const SizedBox.shrink();
        }

        final accent = context.accentColor;
        final duration = podcast.currentDuration > Duration.zero
            ? podcast.currentDuration
            : episode.duration;
        final durationMs = duration.inMilliseconds;
        final maxValue = durationMs > 0 ? durationMs.toDouble() : 1.0;

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 10),
            child: ImmersiveLiquidGlass(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
                bottom: Radius.circular(24),
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                    ),
                  ),
                  const SizedBox(height: AppDimens.spacingLg),
                  Row(
                    children: [
                      PodcastArtwork(
                        imageUrl: episode.imageUrl,
                        size: 62,
                        radius: 10,
                      ),
                      const SizedBox(width: AppDimens.spacingMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'podcast_now_playing'.tr(),
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: AppDimens.spacingXxs),
                            Text(
                              episode.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppDimens.spacingXxs),
                            Text(
                              episode.showTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.62),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimens.spacingLg),
                  StreamBuilder<Duration>(
                    stream: player.playerService.positionStream,
                    builder: (context, snapshot) {
                      final position = snapshot.data ?? Duration.zero;
                      final value = position.inMilliseconds
                          .clamp(0, maxValue.toInt())
                          .toDouble();
                      return Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              activeTrackColor: accent,
                              inactiveTrackColor: Colors.white.withValues(
                                alpha: 0.14,
                              ),
                              thumbColor: Colors.white,
                              overlayColor: accent.withValues(alpha: 0.18),
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: value,
                              min: 0,
                              max: maxValue,
                              onChanged: (next) => podcast.seek(
                                Duration(milliseconds: next.round()),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDimens.spacingXs,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  formatPodcastTime(position),
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  formatPodcastTime(duration),
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppDimens.spacingSm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ControlButton(
                        icon: Icons.replay_10_rounded,
                        onTap: () =>
                            podcast.seekBy(const Duration(seconds: -15)),
                      ),
                      _ControlButton(
                        icon: Icons.skip_previous_rounded,
                        onTap: podcast.playPrevious,
                      ),
                      _PlayPauseButton(podcast: podcast),
                      _ControlButton(
                        icon: Icons.skip_next_rounded,
                        onTap: podcast.playNext,
                      ),
                      _ControlButton(
                        icon: Icons.forward_10_rounded,
                        onTap: () =>
                            podcast.seekBy(const Duration(seconds: 15)),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimens.spacingLg),
                  Row(
                    children: [
                      _PillAction(
                        icon: Icons.favorite_rounded,
                        label: podcast.isFavorite(episode.id)
                            ? 'podcast_favorited'.tr()
                            : 'podcast_favorite'.tr(),
                        isActive: podcast.isFavorite(episode.id),
                        onTap: () => podcast.toggleFavorite(episode),
                        accent: accent,
                      ),
                      const SizedBox(width: AppDimens.spacingSm),
                      _PillAction(
                        icon: Icons.speed_rounded,
                        label: 'x',
                        onTap: podcast.cycleSpeed,
                        accent: accent,
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => _showQueue(context),
                        tooltip: 'queue'.tr(),
                        icon: Icon(
                          Icons.queue_music_rounded,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({required this.podcast});

  final PodcastProvider podcast;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: context.read<PlayerProvider>().playerService.playingStream,
      builder: (context, snapshot) {
        final isPlaying = snapshot.data ?? podcast.isPlaying;
        return Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.58),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: IconButton(
            onPressed: podcast.togglePlayPause,
            iconSize: 34,
            icon: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      iconSize: 28,
      icon: Icon(icon, color: Colors.white.withValues(alpha: 0.86)),
    );
  }
}

class _PillAction extends StatelessWidget {
  const _PillAction({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.accent,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color accent;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.spacingMd,
            vertical: AppDimens.spacingSm,
          ),
          decoration: BoxDecoration(
            color: isActive
                ? accent.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppDimens.radiusPill),
            border: Border.all(
              color: isActive
                  ? accent.withValues(alpha: 0.45)
                  : ImmersiveTokens.glassEdge,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: AppDimens.iconSm,
                color: isActive ? accent : Colors.white.withValues(alpha: 0.72),
              ),
              const SizedBox(width: AppDimens.spacingXs),
              Text(
                label,
                style: TextStyle(
                  color: isActive
                      ? accent
                      : Colors.white.withValues(alpha: 0.72),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
