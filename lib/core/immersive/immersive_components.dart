import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'immersive_liquid_glass.dart';
import 'immersive_mini_player.dart';
import 'immersive_tokens.dart';
import '../utils/rtl_utils.dart';

class ImmersiveTopBar extends StatelessWidget {
  const ImmersiveTopBar({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.titleStyle,
    this.onProfileTap,
    this.actions = const [],
    this.collapsed = false,
  });

  final String title;
  final Widget? leading;
  final String? subtitle;
  final TextStyle? titleStyle;
  final VoidCallback? onProfileTap;
  final List<Widget> actions;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget? profileButton;
    if (onProfileTap != null) {
      profileButton = ImmersiveLiquidGlass(
        borderRadius: BorderRadius.circular(20),
        interactive: true,
        child: GestureDetector(
          onTap: onProfileTap,
          child: Semantics(
            button: true,
            label: 'Profile',
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.32),
                  width: 1,
                ),
                image: const DecorationImage(
                  image: AssetImage('assets/app_icon.png'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final content = Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: AnimatedSize(
            duration: ImmersiveTokens.mediumDuration,
            curve: Curves.easeOutCubic,
            alignment: AlignmentDirectional.centerStart,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: collapsed ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: collapsed
                      ? textTheme.titleSmall ?? ImmersiveTokens.title
                      : titleStyle ??
                            textTheme.displayLarge ??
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
        if (profileButton != null) ...[const SizedBox(width: 8), profileButton],
      ],
    );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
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
            ? Material(
                key: const ValueKey('collapsed'),
                color: ImmersiveTokens.raisedSurface.withValues(alpha: 0.9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: ImmersiveTokens.glassEdge),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: content,
                ),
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
    required this.podcastsLabel,
    required this.profileLabel,
    required this.searchLabel,
  });

  /// 0 = Home, 1 = Library, 2 = Podcasts, 3 = Profile, 4 = Search.
  final int index;
  final ValueChanged<int> onChanged;
  final String homeLabel;
  final String libraryLabel;
  final String podcastsLabel;
  final String profileLabel;
  final String searchLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent =
        theme.extension<MusiXAccent>()?.color ?? ImmersiveTokens.accent;
    final primary =
        theme.textTheme.bodyLarge?.color ?? ImmersiveTokens.textPrimary;
    final inactive = primary.withValues(alpha: 0.58);

    Widget tab({
      required int tabIndex,
      required IconData icon,
      required String label,
    }) {
      final selected = index == tabIndex;
      final color = selected ? accent : inactive;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onChanged(tabIndex),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: ImmersiveTokens.tabIconSize, color: color),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: ImmersiveTokens.fontFamily,
                      fontSize: ImmersiveTokens.tabLabelSize,
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: ImmersiveTokens.tabBarMaxWidth,
        ),
        child: Row(
          children: [
            Expanded(
              child: ImmersiveLiquidGlass(
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      tab(
                        tabIndex: 0,
                        icon: Icons.home_rounded,
                        label: homeLabel,
                      ),
                      tab(
                        tabIndex: 1,
                        icon: Icons.library_music_rounded,
                        label: libraryLabel,
                      ),
                      tab(
                        tabIndex: 2,
                        icon: Icons.podcasts_rounded,
                        label: podcastsLabel,
                      ),
                      tab(
                        tabIndex: 3,
                        icon: Icons.person_rounded,
                        label: profileLabel,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              selected: index == 4,
              label: searchLabel,
              child: ImmersiveLiquidGlass(
                borderRadius: BorderRadius.circular(28),
                interactive: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: () => onChanged(4),
                  child: SizedBox(
                    width: 60,
                    height: 60,
                    child: Icon(
                      Icons.search_rounded,
                      color: index == 4 ? accent : inactive,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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
    required this.podcastsLabel,
    required this.profileLabel,
    required this.searchLabel,
    this.miniPlayer,
    this.onExpandPlayer,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final String homeLabel;
  final String libraryLabel;
  final String podcastsLabel;
  final String profileLabel;
  final String searchLabel;
  final Widget? miniPlayer;
  final VoidCallback? onExpandPlayer;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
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
              podcastsLabel: podcastsLabel,
              profileLabel: profileLabel,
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

class ImmersiveBackButton extends StatelessWidget {
  const ImmersiveBackButton({super.key, this.onPressed, this.color});

  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconColor =
        color ?? (Theme.of(context).textTheme.bodyLarge?.color ?? Colors.white);
    return ImmersiveLiquidGlass(
      borderRadius: BorderRadius.circular(22),
      interactive: true,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed ?? () => Navigator.of(context).maybePop(),
            child: Semantics(
              button: true,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              child: Tooltip(
                message: MaterialLocalizations.of(context).backButtonTooltip,
                child: Icon(backArrowIcon(context), color: iconColor, size: 20),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
