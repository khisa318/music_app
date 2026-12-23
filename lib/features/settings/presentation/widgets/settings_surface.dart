import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/utils/rtl_utils.dart';

bool isSettingsImmersiveMobile(BuildContext context) {
  final platform = Theme.of(context).platform;
  return !kIsWeb &&
      MediaQuery.sizeOf(context).width < 600 &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
}

bool settingsDarkMode(BuildContext context, bool isDarkMode) =>
    isSettingsImmersiveMobile(context) || isDarkMode;

/// The single source of truth for the "card" look used across every settings
/// surface, so sections can never drift apart again.
///
/// Follows the About MusiX design the Profile tab is built on: a soft accent
/// gradient, an accent hairline and a coloured lift instead of a flat slab
/// with a hard border.
class SettingsSurface extends StatelessWidget {
  final Widget child;
  final bool isDarkMode;
  final Color accentColor;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final double radius;
  final Clip clipBehavior;

  const SettingsSurface({
    super.key,
    required this.child,
    required this.isDarkMode,
    required this.accentColor,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.color,
    this.radius = ImmersiveTokens.cardRadius,
    this.clipBehavior = Clip.antiAlias,
  });

  @override
  Widget build(BuildContext context) {
    final mobile = isSettingsImmersiveMobile(context);
    // An explicit `color` means the caller asked for a flat surface (the update
    // banner), so the accent treatment is skipped rather than layered on top.
    final tinted = color == null && !mobile;

    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (mobile ? Colors.black : ImmersiveTokens.glassFill),
        gradient: tinted
            ? LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [
                  accentColor.withValues(alpha: 0.08),
                  accentColor.withValues(alpha: 0.02),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: tinted ? ImmersiveTokens.glassEdge : ImmersiveTokens.separator,
          width: AppDimens.borderWidthThin,
        ),
        boxShadow: mobile
            ? const []
            : [
                BoxShadow(
                  color: tinted
                      ? accentColor.withValues(alpha: 0.06)
                      : ImmersiveTokens.page.withValues(alpha: 0.35),
                  blurRadius: AppDimens.paddingMd,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: clipBehavior,
        child: child,
      ),
    );
  }
}

/// Hairline separator between rows inside a [SettingsSurface].
///
/// Fades out towards the trailing edge so a long list of rows reads as one
/// card rather than a stack of bars.
class SettingsDivider extends StatelessWidget {
  final bool isDarkMode;
  final double indent;

  const SettingsDivider({
    super.key,
    required this.isDarkMode,
    this.indent = AppDimens.paddingLg,
  });

  @override
  Widget build(BuildContext context) {
    final color = ImmersiveTokens.separator;

    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent),
      child: isSettingsImmersiveMobile(context)
          ? Container(height: AppDimens.dividerHeight, color: color)
          : Container(
              height: AppDimens.dividerHeight,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [color, color.withValues(alpha: 0)],
                ),
              ),
            ),
    );
  }
}

/// Trailing chevron used by every navigable settings row.
class SettingsChevron extends StatelessWidget {
  final bool isDarkMode;
  final Color accentColor;
  final bool muted;

  const SettingsChevron({
    super.key,
    required this.isDarkMode,
    required this.accentColor,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final mobile = isSettingsImmersiveMobile(context);
    return Icon(
      forwardChevronIcon(context),
      size: AppDimens.iconLg,
      color: mobile
          ? ImmersiveTokens.textSecondary
          : muted
          ? ImmersiveTokens.textTertiary.withValues(alpha: 0.35)
          : accentColor,
    );
  }
}

/// Colours and metrics shared by the settings design system.
class SettingsPalette {
  const SettingsPalette._();

  static Color borderColor(bool isDarkMode) => ImmersiveTokens.separator;

  static Color mutedTextColor(bool isDarkMode) => ImmersiveTokens.textSecondary;

  static Color fillColor(bool isDarkMode, Color accentColor, double alpha) =>
      accentColor.withValues(alpha: alpha);
}

/// Page header shared by the settings screen and all of its sub-pages.
///
/// Matches the Profile tab: the accent spotlight fades down into the page
/// background, and the section icon sits in the same glowing gradient chip the
/// Profile cards use, so every settings page reads as part of the same product.
class SettingsAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final IconData icon;
  final bool isDarkMode;
  final Color accentColor;
  final String? subtitle;
  final bool showBackButton;
  final List<Widget> actions;

  const SettingsAppBar({
    super.key,
    required this.title,
    required this.icon,
    required this.isDarkMode,
    required this.accentColor,
    this.subtitle,
    this.showBackButton = true,
    this.actions = const [],
  });

  @override
  Size get preferredSize => Size.fromHeight(
    subtitle == null ? kToolbarHeight : kToolbarHeight + AppDimens.spacingMd,
  );

  @override
  Widget build(BuildContext context) {
    final mobile = isSettingsImmersiveMobile(context);
    final effectiveDarkMode = settingsDarkMode(context, isDarkMode);
    final textScale = MediaQuery.of(context).textScaler.scale(1.0);
    final iconScale = textScale > 1.0
        ? (1.0 / textScale).clamp(0.75, 1.0).toDouble()
        : 1.0;
    const backgroundColor = Colors.transparent;

    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: Colors.transparent,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      toolbarHeight: kToolbarHeight,
      flexibleSpace: Container(
        decoration: mobile
            ? const BoxDecoration(color: Colors.black)
            : BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [ImmersiveTokens.glassTintLarge, backgroundColor],
                ),
              ),
      ),
      title: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: AppDimens.paddingLg,
          end: AppDimens.paddingSm,
        ),
        child: Row(
          children: [
            if (showBackButton) ...[
              _CircleAction(
                isDarkMode: isDarkMode,
                icon: backArrowIcon(context),
                iconScale: iconScale,
                onPressed: () => Navigator.maybePop(context),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              ),
              const SizedBox(width: AppDimens.spacingSm),
            ],

            Container(
              width: 42,
              height: 42,
              decoration: mobile
                  ? BoxDecoration(
                      color: ImmersiveTokens.raisedSurface,
                      borderRadius: BorderRadius.circular(
                        ImmersiveTokens.buttonRadius,
                      ),
                      border: Border.all(color: ImmersiveTokens.separator),
                    )
                  : BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [
                          accentColor,
                          accentColor.withValues(alpha: 0.7),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(
                        ImmersiveTokens.buttonRadius,
                      ),
                      border: Border.all(color: ImmersiveTokens.glassEdge),
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.3),
                          blurRadius: AppDimens.spacingSm,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
              child: Icon(
                icon,
                color: ImmersiveTokens.textPrimary,
                size: 22 * iconScale,
              ),
            ),

            const SizedBox(width: AppDimens.spacingMd),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.titleLg(
                      isDarkMode: effectiveDarkMode,
                    ).copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: AppTextStyles.caption(
                        isDarkMode: effectiveDarkMode,
                      ).copyWith(color: ImmersiveTokens.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),

            ...actions,
          ],
        ),
      ),
    );
  }
}

/// Neutral circular button used for app bar actions.
class _CircleAction extends StatelessWidget {
  final bool isDarkMode;
  final IconData icon;
  final VoidCallback onPressed;
  final double iconScale;
  final String? tooltip;

  const _CircleAction({
    required this.isDarkMode,
    required this.icon,
    required this.onPressed,
    required this.iconScale,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: 42,
      height: 42,
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(
          icon,
          size: 20 * iconScale,
          color: ImmersiveTokens.textPrimary,
        ),
      ),
    );
    if (isSettingsImmersiveMobile(context)) return button;

    return LiquidGlass(
      borderRadius: BorderRadius.circular(21),
      blur: 14,
      tint: ImmersiveTokens.textPrimary,
      opacity: 0.08,
      child: button,
    );
  }
}

/// Scaffold used by every settings sub-page so they all look identical.
class SettingsSubPageScaffold extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget body;
  final List<Widget> actions;
  final String? subtitle;
  final bool leading;

  const SettingsSubPageScaffold({
    super.key,
    required this.title,
    required this.icon,
    required this.body,
    this.actions = const [],
    this.subtitle,
    this.leading = true,
  });

  @override
  Widget build(BuildContext context) {
    final mobile = isSettingsImmersiveMobile(context);
    final settingsProvider = context.read<SettingsProvider>();
    final isDarkMode = settingsProvider.themeMode == ThemeMode.dark;
    final accentColor = settingsProvider.accentColor;

    return Scaffold(
      backgroundColor: mobile ? Colors.black : Colors.transparent,
      appBar: SettingsAppBar(
        title: title,
        icon: icon,
        subtitle: subtitle,
        isDarkMode: isDarkMode,
        accentColor: accentColor,
        showBackButton: leading,
        actions: actions,
      ),
      body: body,
    );
  }
}
