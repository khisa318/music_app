import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_glass.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_theme.dart';

class ImmersiveSearchCategory {
  const ImmersiveSearchCategory({
    required this.label,
    required this.query,
    required this.icon,
    required this.color,
  });

  final String label;
  final String query;
  final IconData icon;
  final Color color;
}

const List<ImmersiveSearchCategory> immersiveSearchCategories = [
  ImmersiveSearchCategory(
    label: 'Pop',
    query: 'pop music',
    icon: Icons.star_rounded,
    color: Color(0xFFFF4FE3),
  ),
  ImmersiveSearchCategory(
    label: 'Rock',
    query: 'rock music',
    icon: Icons.electric_bolt_rounded,
    color: Color(0xFFFF6363),
  ),
  ImmersiveSearchCategory(
    label: 'Hip-Hop',
    query: 'hip hop music',
    icon: Icons.mic_rounded,
    color: Color(0xFF7A5CFF),
  ),
  ImmersiveSearchCategory(
    label: 'R&B',
    query: 'rnb music',
    icon: Icons.favorite_rounded,
    color: Color(0xFFB863FF),
  ),
  ImmersiveSearchCategory(
    label: 'Jazz',
    query: 'jazz music',
    icon: Icons.piano_rounded,
    color: Color(0xFF3F51B5),
  ),
  ImmersiveSearchCategory(
    label: 'Electronic',
    query: 'electronic music',
    icon: Icons.graphic_eq_rounded,
    color: Color(0xFF00BCD4),
  ),
  ImmersiveSearchCategory(
    label: 'Classical',
    query: 'classical music',
    icon: Icons.music_note_rounded,
    color: Color(0xFFB8860B),
  ),
  ImmersiveSearchCategory(
    label: 'Country',
    query: 'country music',
    icon: Icons.landscape_rounded,
    color: Color(0xFF808000),
  ),
  ImmersiveSearchCategory(
    label: 'Reggae',
    query: 'reggae music',
    icon: Icons.waves_rounded,
    color: Color(0xFF00A86B),
  ),
  ImmersiveSearchCategory(
    label: 'K-Pop',
    query: 'kpop music',
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFFFF6EC7),
  ),
  ImmersiveSearchCategory(
    label: 'Latin',
    query: 'latin music',
    icon: Icons.local_fire_department_rounded,
    color: Color(0xFFFF8C42),
  ),
  ImmersiveSearchCategory(
    label: 'Metal',
    query: 'metal music',
    icon: Icons.bolt_rounded,
    color: Color(0xFF546E7A),
  ),
  ImmersiveSearchCategory(
    label: 'Blues',
    query: 'blues music',
    icon: Icons.nightlife_rounded,
    color: Color(0xFF1976D2),
  ),
  ImmersiveSearchCategory(
    label: 'Soul',
    query: 'soul music',
    icon: Icons.spa_rounded,
    color: Color(0xFF8E24AA),
  ),
  ImmersiveSearchCategory(
    label: 'Dance',
    query: 'dance music',
    icon: Icons.disc_full_rounded,
    color: Color(0xFF26C6DA),
  ),
  ImmersiveSearchCategory(
    label: 'Indie',
    query: 'indie music',
    icon: Icons.headphones_rounded,
    color: Color(0xFF5C6BC0),
  ),
];

class ImmersiveSearchChipRow extends StatelessWidget {
  const ImmersiveSearchChipRow({
    super.key,
    required this.labels,
    required this.onSelected,
    this.selectedIndex = -1,
    this.icons,
    this.colors,
    this.onRemoved,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<IconData>? icons;
  final List<Color>? colors;
  final ValueChanged<int>? onRemoved;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);
    final reduceEffects =
        Provider.of<SettingsProvider?>(context)?.reduceEffectsEnabled ?? false;

    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: ImmersiveTokens.gutter),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final selected = index == selectedIndex;
          final icon = icons != null && index < icons!.length
              ? icons![index]
              : null;
          final color = colors != null && index < colors!.length
              ? colors![index]
              : accent;

          final content = GestureDetector(
            onTap: () => onSelected(index),
            child: Semantics(
              button: true,
              selected: selected,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: selected ? accent : color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    labels[index],
                    style: ImmersiveTokens.subhead.copyWith(
                      color: selected ? accent : ImmersiveTokens.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (onRemoved != null) ...[
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => onRemoved!(index),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: ImmersiveTokens.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );

          return selected
              ? ImmersiveLiquidGlass(
                  reduceEffects: reduceEffects,
                  borderRadius: BorderRadius.circular(21),
                  tint: accent.withValues(alpha: 0.18),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  interactive: true,
                  child: content,
                )
              : ImmersiveGlass(
                  borderRadius: BorderRadius.circular(21),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: content,
                );
        },
      ),
    );
  }
}

class ImmersiveSearchField extends StatelessWidget {
  const ImmersiveSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onVoice,
    required this.modeLabels,
    required this.selectedMode,
    required this.onModeChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onVoice;
  final List<String> modeLabels;
  final int selectedMode;
  final ValueChanged<int> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);
    final reduceEffects =
        Provider.of<SettingsProvider?>(context)?.reduceEffectsEnabled ?? false;

    return Column(
      children: [
        ImmersiveLiquidGlass(
          reduceEffects: reduceEffects,
          borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
          tint: Colors.white.withValues(alpha: 0.1),
          interactive: true,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: ImmersiveTokens.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    style: ImmersiveTokens.body,
                    cursorColor: accent,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: ImmersiveTokens.body.copyWith(
                        color: ImmersiveTokens.textTertiary,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                if (controller.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    color: ImmersiveTokens.textSecondary,
                    onPressed: onClear,
                  ),
                IconButton(
                  tooltip: 'Voice search',
                  icon: const Icon(Icons.mic_rounded),
                  color: accent,
                  onPressed: onVoice,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ImmersiveSearchChipRow(
          labels: modeLabels,
          selectedIndex: selectedMode,
          onSelected: onModeChanged,
        ),
      ],
    );
  }
}

class ImmersiveSearchResultRow extends StatelessWidget {
  const ImmersiveSearchResultRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.onTap,
    this.onLongPress,
    this.isPlaying = false,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);

    return Semantics(
      button: true,
      label: title,
      child: InkWell(
        borderRadius: BorderRadius.circular(ImmersiveTokens.buttonRadius),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ImmersiveTokens.gutter,
            vertical: 8,
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  ImmersiveTokens.coverSmallRadius,
                ),
                child: imageUrl.isEmpty
                    ? Container(
                        width: 48,
                        height: 48,
                        color: ImmersiveTokens.raisedSurface,
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: ImmersiveTokens.textTertiary,
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: imageUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorWidget: (context, url, error) => Container(
                          width: 48,
                          height: 48,
                          color: ImmersiveTokens.raisedSurface,
                          child: const Icon(
                            Icons.music_note_rounded,
                            color: ImmersiveTokens.textTertiary,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ImmersiveTokens.bodyStrong.copyWith(
                        color: isPlaying ? accent : ImmersiveTokens.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty) const SizedBox(height: 2),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ImmersiveTokens.caption,
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onLongPress != null)
                    IconButton(
                      tooltip: 'song_options'.tr(),
                      icon: const Icon(Icons.more_vert_rounded),
                      color: ImmersiveTokens.textSecondary,
                      onPressed: onLongPress,
                    ),
                  const Icon(
                    Icons.play_arrow_rounded,
                    color: ImmersiveTokens.textTertiary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _accentOf(BuildContext context) =>
    Theme.of(context).extension<MusiXAccent>()?.color ?? ImmersiveTokens.accent;
