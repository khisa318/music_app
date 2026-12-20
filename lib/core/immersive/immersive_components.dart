import 'package:flutter/material.dart';
import 'package:liquidum/liquidum.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import 'immersive_liquid_glass.dart';
import 'immersive_mini_player.dart';
import 'immersive_tokens.dart';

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
        reduceEffects:
            Provider.of<SettingsProvider?>(
              context,
              listen: false,
            )?.reduceEffectsEnabled ??
            false,
        borderRadius: BorderRadius.circular(20),
        tint: Colors.white.withValues(alpha: 0.1),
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
            alignment: Alignment.centerLeft,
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

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: ImmersiveTokens.tabBarMaxWidth,
        ),
        child: GlassTabBar(
          items: [
            GlassTabItem(
              icon: const Icon(Icons.home_rounded),
              selectedIcon: const Icon(Icons.home_rounded),
              label: homeLabel,
            ),
            GlassTabItem(
              icon: const Icon(Icons.library_music_rounded),
              selectedIcon: const Icon(Icons.library_music_rounded),
              label: libraryLabel,
            ),
            GlassTabItem(
              icon: const Icon(Icons.podcasts_rounded),
              selectedIcon: const Icon(Icons.podcasts_rounded),
              label: podcastsLabel,
            ),
            GlassTabItem(
              icon: const Icon(Icons.person_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: profileLabel,
            ),
          ],
          search: GlassTabItem(
            icon: const Icon(Icons.search_rounded),
            selectedIcon: const Icon(Icons.search_rounded),
            label: searchLabel,
          ),
          selectedIndex: index,
          onSelected: onChanged,
          onReselected: onChanged,
          selectedColor: accent,
          unselectedColor: inactive,
          glassColor: Colors.white.withValues(alpha: 0.10),
          indicatorColor: accent.withValues(alpha: 0.28),
          brightness: Brightness.dark,
          adaptive: true,
          labelStyle: const TextStyle(
            fontFamily: ImmersiveTokens.fontFamily,
            fontSize: ImmersiveTokens.tabLabelSize,
          ),
          padding: const EdgeInsets.all(ImmersiveTokens.tabPillInset),
          reduceTransparency: Provider.of<SettingsProvider>(
            context,
          ).reduceEffectsEnabled,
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
      reduceEffects:
          Provider.of<SettingsProvider?>(
            context,
            listen: false,
          )?.reduceEffectsEnabled ??
          false,
      borderRadius: BorderRadius.circular(22),
      tint: Colors.white,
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
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: iconColor,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
