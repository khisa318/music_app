import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'immersive_glass.dart';
import 'immersive_mini_player.dart';
import 'immersive_tokens.dart';

class ImmersiveTopBar extends StatelessWidget {
  const ImmersiveTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onProfileTap,
    this.actions = const [],
    this.collapsed = false,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onProfileTap;
  final List<Widget> actions;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent =
        Theme.of(context).extension<MusiXAccent>()?.color ??
        ImmersiveTokens.accent;

    final content = Row(
      children: [
        Expanded(
          child: AnimatedSize(
            duration: ImmersiveTokens.mediumDuration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: collapsed ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (collapsed
                          ? textTheme.titleSmall
                          : textTheme.displayLarge) ??
                      ImmersiveTokens.largeTitle,
                ),
                if (!collapsed && subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium ?? ImmersiveTokens.subhead,
                  ),
                ],
              ],
            ),
          ),
        ),
        ...actions,
        if (onProfileTap != null) ...[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onProfileTap,
            child: Semantics(
              button: true,
              label: 'Profile',
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 2),
                  image: const DecorationImage(
                    image: AssetImage('assets/app_icon.png'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ImmersiveTokens.gutter,
        16,
        ImmersiveTokens.gutter,
        8,
      ),
      child: AnimatedSwitcher(
        duration: ImmersiveTokens.mediumDuration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: collapsed
            ? ImmersiveGlass(
                key: const ValueKey('collapsed'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: content,
              )
            : content,
      ),
    );
  }
}

class ImmersiveTabBar extends StatelessWidget {
  const ImmersiveTabBar({
    super.key,
    required this.index,
    required this.onChanged,
    required this.homeLabel,
    required this.libraryLabel,
    required this.searchLabel,
  });

  /// 0 = Home, 1 = Library, 2 = Search.
  final int index;
  final ValueChanged<int> onChanged;
  final String homeLabel;
  final String libraryLabel;
  final String searchLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent =
        theme.extension<MusiXAccent>()?.color ?? ImmersiveTokens.accent;
    final primary =
        theme.textTheme.bodyLarge?.color ?? ImmersiveTokens.textPrimary;
    final inactive = primary.withValues(alpha: 0.58);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(240.0, ImmersiveTokens.tabBarMaxWidth)
            : ImmersiveTokens.tabBarMaxWidth;

        return Center(
          child: SizedBox(
            width: width.toDouble(),
            child: Row(
              children: [
                Expanded(
                  child: LiquidGlass(
                    borderRadius: BorderRadius.circular(30),
                    blur: 18,
                    tint: Colors.white,
                    opacity: 0.12,
                    padding: const EdgeInsets.all(ImmersiveTokens.tabPillInset),
                    child: Row(
                      children: [
                        Expanded(
                          child: _Tab(
                            icon: Icons.home_rounded,
                            label: homeLabel,
                            selected: index == 0,
                            accent: accent,
                            activeColor: primary,
                            inactiveColor: inactive,
                            onTap: () => onChanged(0),
                          ),
                        ),
                        Expanded(
                          child: _Tab(
                            icon: Icons.library_music_rounded,
                            label: libraryLabel,
                            selected: index == 1,
                            accent: accent,
                            activeColor: primary,
                            inactiveColor: inactive,
                            onTap: () => onChanged(1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 56,
                  child: LiquidGlass(
                    borderRadius: BorderRadius.circular(30),
                    blur: 18,
                    tint: Colors.white,
                    opacity: 0.12,
                    child: IconButton(
                      iconSize: ImmersiveTokens.tabIconSize,
                      color: index == 2 ? accent : inactive,
                      onPressed: () => onChanged(2),
                      tooltip: searchLabel,
                      icon: const Icon(Icons.search_rounded),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ImmersiveBottomChrome extends StatelessWidget {
  const ImmersiveBottomChrome({
    super.key,
    required this.index,
    required this.onChanged,
    required this.homeLabel,
    required this.libraryLabel,
    required this.searchLabel,
    this.miniPlayer,
    this.onExpandPlayer,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final String homeLabel;
  final String libraryLabel;
  final String searchLabel;
  final Widget? miniPlayer;
  final VoidCallback? onExpandPlayer;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ImmersiveTokens.gutter,
          0,
          ImmersiveTokens.gutter,
          10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (miniPlayer != null && onExpandPlayer != null) ...[
              ImmersiveMiniPlayer(
                onExpand: onExpandPlayer!,
                child: SizedBox(
                  height: ImmersiveTokens.rowHeight,
                  child: miniPlayer,
                ),
              ),
              const SizedBox(height: 10),
            ],
            ImmersiveTabBar(
              index: index,
              onChanged: onChanged,
              homeLabel: homeLabel,
              libraryLabel: libraryLabel,
              searchLabel: searchLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class ImmersiveBottomClearance extends StatelessWidget {
  const ImmersiveBottomClearance({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: ImmersiveTokens.bottomChrome);
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? activeColor : inactiveColor;

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: AnimatedContainer(
        duration: ImmersiveTokens.mediumDuration,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: selected
              ? Border.all(color: accent.withValues(alpha: 0.5))
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: ImmersiveTokens.fadeDuration,
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? accent.withValues(alpha: 0.22) : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                border: selected ? Border.all(color: Colors.white.withValues(alpha: 0.22)) : null,
              ),
              child: Icon(
                icon,
                size: ImmersiveTokens.tabIconSize,
                color: selected ? accent : inactiveColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontSize: ImmersiveTokens.tabLabelSize,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class ImmersiveBackButton extends StatelessWidget {
  const ImmersiveBackButton({super.key, this.onPressed, this.color});

  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? (Theme.of(context).textTheme.bodyLarge?.color ?? Colors.white);
    return LiquidGlass(
      borderRadius: BorderRadius.circular(22),
      blur: 16,
      tint: Colors.white,
      opacity: 0.12,
      child: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: iconColor, size: 20),
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      ),
    );
  }
}
