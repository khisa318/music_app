import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/theme/app_theme.dart';

class ImmersiveSearchCategory {
  const ImmersiveSearchCategory({
    required this.label,
    required this.query,
    required this.icon,
  });

  final String label;
  final String query;
  final IconData icon;
}

const List<ImmersiveSearchCategory> immersiveSearchCategories = [
  ImmersiveSearchCategory(
    label: 'Pop',
    query: 'pop music',
    icon: Icons.star_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Rock',
    query: 'rock music',
    icon: Icons.electric_bolt_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Hip-Hop',
    query: 'hip hop music',
    icon: Icons.mic_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'R&B',
    query: 'rnb music',
    icon: Icons.favorite_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Jazz',
    query: 'jazz music',
    icon: Icons.piano_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Electronic',
    query: 'electronic music',
    icon: Icons.graphic_eq_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Classical',
    query: 'classical music',
    icon: Icons.music_note_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Country',
    query: 'country music',
    icon: Icons.landscape_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Reggae',
    query: 'reggae music',
    icon: Icons.waves_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'K-Pop',
    query: 'kpop music',
    icon: Icons.auto_awesome_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Latin',
    query: 'latin music',
    icon: Icons.local_fire_department_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Metal',
    query: 'metal music',
    icon: Icons.bolt_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Blues',
    query: 'blues music',
    icon: Icons.nightlife_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Soul',
    query: 'soul music',
    icon: Icons.spa_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Dance',
    query: 'dance music',
    icon: Icons.disc_full_rounded,
  ),
  ImmersiveSearchCategory(
    label: 'Indie',
    query: 'indie music',
    icon: Icons.headphones_rounded,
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
    this.removeTooltip,
  }) : assert(onRemoved == null || removeTooltip != null);

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<IconData>? icons;
  final List<Color>? colors;
  final ValueChanged<int>? onRemoved;
  final String? removeTooltip;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);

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
                    IconButton(
                      tooltip: removeTooltip,
                      onPressed: () => onRemoved!(index),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 32,
                      ),
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      color: ImmersiveTokens.textTertiary,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ],
              ),
            ),
          );

          return Material(
            color: selected
                ? accent.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.07),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(21),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: content,
            ),
          );
        },
      ),
    );
  }
}

class ImmersiveSearchEmptyState extends StatelessWidget {
  const ImmersiveSearchEmptyState({
    super.key,
    required this.query,
    required this.title,
    required this.description,
    required this.clearLabel,
    required this.onClear,
  });

  final String query;
  final String title;
  final String description;
  final String clearLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final accent = _accentOf(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ImmersiveTokens.gutter,
        32,
        ImmersiveTokens.gutter,
        16,
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: ImmersiveTokens.raisedSurface.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
          border: Border.all(color: ImmersiveTokens.glassEdge),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, color: accent, size: 30),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: ImmersiveTokens.title,
            ),
            if (query.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                query,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: ImmersiveTokens.caption.copyWith(
                  color: ImmersiveTokens.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: ImmersiveTokens.subhead.copyWith(
                color: ImmersiveTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(clearLabel),
            ),
          ],
        ),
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

    return Column(
      children: [
        Material(
          color: Colors.white.withValues(alpha: 0.07),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 60,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
