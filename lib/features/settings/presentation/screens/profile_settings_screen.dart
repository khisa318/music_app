import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/models/ota_model.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;
import '../../../downloads/presentation/screens/downloads_screen.dart';
import '../../../main_screen/presentation/screens/full_player_screen.dart';
import '../../../ota/data/providers/ota_provider.dart';
import '../../../ota/presentation/screens/ota_screen.dart';
import '../../../player/presentation/screens/player_ui.dart';
import '../../../stats/presentation/screens/stats_screen.dart';
import '../widgets/audio_settings_section.dart';
import '../widgets/custom_dropdown.dart';
import '../widgets/general_settings_section.dart';
import '../widgets/settings_item.dart'
    show SettingsGroup, SettingsItem, SettingsToggleItem;
import '../widgets/settings_surface.dart'
    show SettingsAppBar, SettingsChevron, isSettingsImmersiveMobile;
import 'about_screen.dart';
import 'export_import_settings.dart';
import 'spotify_account_screen.dart';
import 'youtube_account_screen.dart';
import 'youtube_cookies_screen.dart';
import '../../../../core/utils/rtl_utils.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  static final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settingsProvider = Provider.of<SettingsProvider>(
        context,
        listen: false,
      );
      if (settingsProvider.updateCheckEnabled) {
        final otaProvider = Provider.of<OTAProvider>(context, listen: false);
        if (otaProvider.status == OTAStatus.idle &&
            otaProvider.updateInfo == null) {
          otaProvider.checkForUpdates();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Selector<
      SettingsProvider,
      ({bool isDarkMode, Color accentColor, String language})
    >(
      selector: (context, settingsProvider) => (
        isDarkMode: settingsProvider.themeMode == ThemeMode.dark,
        accentColor: settingsProvider.accentColor,
        language: settingsProvider.language,
      ),
      builder: (context, themeData, child) {
        final mobile = isSettingsImmersiveMobile(context);
        final isDarkMode = mobile || themeData.isDarkMode;
        final accentColor = mobile ? Colors.white : themeData.accentColor;

        final screenWidth = MediaQuery.sizeOf(context).width;
        final isDesktop = screenWidth >= AppDimens.breakpointDesktop;
        final isTablet =
            screenWidth >= AppDimens.breakpointTabletShort &&
            screenWidth < AppDimens.breakpointDesktop;
        final horizontalPadding = isDesktop
            ? AppDimens.spacing4Xl
            : isTablet
            ? AppDimens.spacingXxl
            : AppDimens.paddingXl;
        final maxContentWidth = isDesktop
            ? AppDimens.maxContentWidth
            : double.infinity;
        final logoSize = isDesktop
            ? 120.0
            : isTablet
            ? 110.0
            : 100.0;
        final expandedHeight = isDesktop
            ? 330.0
            : isTablet
            ? 310.0
            : 320.0;

        return Scaffold(
          backgroundColor: mobile ? Colors.black : Colors.transparent,
          appBar: widget.embedded || !mobile
              ? null
              : SettingsAppBar(
                  title: 'settings'.tr(),
                  subtitle: 'app_tagline'.tr(),
                  icon: Icons.tune_rounded,
                  isDarkMode: isDarkMode,
                  accentColor: accentColor,
                  showBackButton: Navigator.of(context).canPop(),
                ),
          body: Consumer<PlayerProvider>(
            builder: (context, playerProvider, child) {
              final hasPlayer =
                  playerProvider.currentSong != null ||
                  playerProvider.lastPlayedSong != null ||
                  playerProvider.currentLocalSong != null;

              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final navIconScale = textScale > 1.0
                  ? (1.0 / textScale).clamp(0.75, 1.0).toDouble()
                  : 1.0;

              final showMiniPlayer = mobile && !widget.embedded && hasPlayer;
              final miniPlayerClearance = showMiniPlayer
                  ? AppDimens.miniPlayerHeight * navIconScale +
                        AppDimens.spacing4Xl +
                        AppDimens.spacingLg
                  : 0.0;
              final bottomPadding = widget.embedded
                  ? AppDimens.bottomDockClearance
                  : AppDimens.spacingXxl + miniPlayerClearance;

              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        if (mobile)
                          _buildMobileHeader(isDarkMode, accentColor)
                        else
                          _buildDesktopHeader(
                            context: context,
                            isDarkMode: isDarkMode,
                            accentColor: accentColor,
                            logoSize: logoSize,
                            expandedHeight: expandedHeight,
                          ),
                        SliverToBoxAdapter(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxContentWidth,
                              ),
                              child: Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                  horizontalPadding,
                                  0,
                                  horizontalPadding,
                                  bottomPadding,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildSectionLabel('app_settings'.tr()),
                                    _buildGlassAction(
                                      icon: Icons.download_done_rounded,
                                      title: 'downloads'.tr(),
                                      subtitle: 'downloads_subtitle'.tr(),
                                      onTap: () => _navigateTo(
                                        context,
                                        const DownloadsScreen(),
                                      ),
                                      accentColor: accentColor,
                                    ),
                                    _buildGlassAction(
                                      icon: Icons.show_chart_rounded,
                                      title: 'stats'.tr(),
                                      subtitle: 'stats_subtitle'.tr(),
                                      onTap: () => _navigateTo(
                                        context,
                                        const StatsScreen(),
                                      ),
                                      accentColor: accentColor,
                                    ),
                                    const SizedBox(height: AppDimens.spacingMd),
                                    _buildSettingsGroups(
                                      isDarkMode: isDarkMode,
                                      accentColor: accentColor,
                                      mobile: mobile,
                                    ),
                                    if (defaultTargetPlatform ==
                                        TargetPlatform.android) ...[
                                      _buildSectionLabel('YouTube Music'),
                                      _buildGlassAction(
                                        icon: Icons.library_music_rounded,
                                        title: 'Connect Google account',
                                        subtitle:
                                            'Import your YouTube playlists',
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const YouTubeAccountScreen(),
                                          ),
                                        ),
                                        accentColor: accentColor,
                                      ),
                                      _buildGlassAction(
                                        icon: Icons.music_note_rounded,
                                        title: 'Connect Spotify',
                                        subtitle:
                                            'Browse playlists and import songs',
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const SpotifyAccountScreen(),
                                          ),
                                        ),
                                        accentColor: accentColor,
                                      ),
                                    ],
                                    _buildSectionLabel('YouTube testing'),
                                    _buildGlassAction(
                                      icon: Icons.cookie_rounded,
                                      title: 'YouTube cookies',
                                      subtitle:
                                          'Paste browser cookies for testing',
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const YouTubeCookiesScreen(),
                                        ),
                                      ),
                                      accentColor: accentColor,
                                    ),
                                    _buildSectionLabel('connect_with_us'.tr()),
                                    _buildConnectCard(
                                      isDarkMode: isDarkMode,
                                      accentColor: accentColor,
                                    ),
                                    _buildSectionLabel('share'.tr()),
                                    _buildGlassAction(
                                      icon: Icons.ios_share_rounded,
                                      title: 'share_app'.tr(),
                                      subtitle: 'share_subtitle'.tr(),
                                      onTap: _shareApp,
                                      accentColor: accentColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (showMiniPlayer)
                    PositionedDirectional(
                      start: AppDimens.spacingLg,
                      end: AppDimens.spacingLg,
                      bottom: AppDimens.spacing4Xl,
                      child: SizedBox(
                        height: AppDimens.miniPlayerHeight * navIconScale,
                        child: PlayerUI(
                          showFullScreen: false,
                          isEmbedded: true,
                          glassOpacity: 0.25,
                          onMinimize: () {},
                          onExpand: () => _showFullPlayerBottomSheet(context),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  SliverToBoxAdapter _buildMobileHeader(bool isDarkMode, Color accentColor) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 32, 20, 28),
        child: Column(
          children: [
            ImmersiveLiquidGlass(
              borderRadius: BorderRadius.circular(22),
              padding: const EdgeInsets.all(10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/app_icon.png',
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('app_name_musix'.tr(), style: ImmersiveTokens.headline),
            const SizedBox(height: 4),
            Text(
              'welcome'.tr(),
              textAlign: TextAlign.center,
              style: ImmersiveTokens.subhead,
            ),
            const SizedBox(height: 12),
            _buildVersionBadge(accentColor, compact: true),
          ],
        ),
      ),
    );
  }

  SliverAppBar _buildDesktopHeader({
    required BuildContext context,
    required bool isDarkMode,
    required Color accentColor,
    required double logoSize,
    required double expandedHeight,
  }) {
    return SliverAppBar(
      expandedHeight: expandedHeight,
      floating: false,
      pinned: true,
      backgroundColor: Colors.transparent,
      automaticallyImplyLeading: false,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                accentColor.withValues(alpha: 0.18),
                ImmersiveTokens.glassTintLarge,
                Colors.transparent,
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: AppDimens.spacing4Xl),
                ImmersiveLiquidGlass(
                  padding: const EdgeInsets.all(AppDimens.paddingXs),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      ImmersiveTokens.coverSmallRadius,
                    ),
                    child: Image.asset(
                      'assets/app_icon.png',
                      width: logoSize,
                      height: logoSize,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: AppDimens.paddingXl),
                Text(
                  'app_name_musix'.tr(),
                  style: AppTextStyles.displayLg(
                    isDarkMode: isDarkMode,
                  ).copyWith(letterSpacing: -0.5),
                ),
                const SizedBox(height: AppDimens.spacingSm),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.paddingXl,
                  ),
                  child: Text(
                    'welcome'.tr(),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyLg(
                      isDarkMode: isDarkMode,
                    ).copyWith(color: ImmersiveTokens.textSecondary),
                  ),
                ),
                const SizedBox(height: AppDimens.spacingLg),
                _buildVersionBadge(accentColor, compact: false),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVersionBadge(Color accentColor, {required bool compact}) {
    return FutureBuilder<PackageInfo>(
      future: _packageInfo,
      builder: (context, snapshot) {
        final version = snapshot.data?.version ?? '...';
        final buildNumber = snapshot.data?.buildNumber ?? '';
        return ImmersiveLiquidGlass(
          borderRadius: BorderRadius.circular(ImmersiveTokens.buttonRadius),
          padding: EdgeInsets.symmetric(
            vertical: compact ? AppDimens.paddingXs : AppDimens.paddingSm,
            horizontal: AppDimens.paddingXl,
          ),
          child: Text(
            'v$version${buildNumber.isNotEmpty ? ' (${'build'.tr()} $buildNumber)' : ''}',
            style:
                (compact
                        ? ImmersiveTokens.caption
                        : AppTextStyles.body2().copyWith(
                            color: ImmersiveTokens.textPrimary,
                          ))
                    .copyWith(color: accentColor),
          ),
        );
      },
    );
  }

  Widget _buildSectionLabel(String title) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(2, 24, 2, 10),
      child: Text(
        title,
        style: ImmersiveTokens.subhead.copyWith(
          color: ImmersiveTokens.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildGlassAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    return ImmersiveLiquidGlass(
      interactive: true,
      margin: const EdgeInsets.only(bottom: AppDimens.spacingSm),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.paddingLg),
            child: Row(
              children: [
                ImmersiveLiquidGlass(
                  borderRadius: BorderRadius.circular(
                    ImmersiveTokens.buttonRadius,
                  ),
                  padding: const EdgeInsets.all(AppDimens.paddingMd),
                  child: Icon(icon, color: accentColor, size: AppDimens.iconLg),
                ),
                const SizedBox(width: AppDimens.spacingLg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: ImmersiveTokens.bodyStrong),
                      const SizedBox(height: AppDimens.spacingXs),
                      Text(
                        subtitle,
                        style: ImmersiveTokens.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(
                  forwardChevronIcon(context),
                  color: ImmersiveTokens.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConnectCard({
    required bool isDarkMode,
    required Color accentColor,
  }) {
    return ImmersiveLiquidGlass(
      padding: const EdgeInsets.all(AppDimens.paddingXl),
      child: Column(
        children: [
          Text(
            'connect_with_us_description'.tr(),
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd(
              isDarkMode: isDarkMode,
            ).copyWith(color: ImmersiveTokens.textSecondary),
          ),
          const SizedBox(height: AppDimens.spacingXl),
          Row(
            children: [
              _buildLink(
                icon: Icons.send_rounded,
                label: 'Telegram',
                iconColor: const Color(0xFF229ED9),
                onTap: () => _launchUrl('https://t.me/MusixUpdates'),
              ),
              _buildLink(
                icon: Icons.code_rounded,
                label: 'GitHub',
                iconColor: const Color(0xFFF0F6FC),
                onTap: () =>
                    _launchUrl('https://github.com/khisa318/music_app'),
              ),
              _buildLink(
                icon: Icons.language_rounded,
                label: 'Website',
                iconColor: const Color(0xFF58A6FF),
                onTap: () => _launchUrl('https://musix-website.vercel.app/'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLink({
    required IconData icon,
    required String label,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(height: 6),
            Text(
              label,
              style: ImmersiveTokens.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsGroups({
    required bool isDarkMode,
    required Color accentColor,
    required bool mobile,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = mobile ? 1 : AppDimens.settingsColumns(width);
        final spacing = AppDimens.spacingLg;
        final columnWidth = columns == 1
            ? double.infinity
            : (width - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: AppDimens.spacingSm,
          children: [
            SizedBox(width: columnWidth, child: const GeneralSettingsSection()),
            SizedBox(width: columnWidth, child: const AudioSettingsSection()),
            SizedBox(
              width: columnWidth,
              child: _buildAppUpdatesGroup(isDarkMode, accentColor),
            ),
            SizedBox(
              width: columnWidth,
              child: _buildDataAndAboutGroup(isDarkMode, accentColor),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAppUpdatesGroup(bool isDarkMode, Color accentColor) {
    return SettingsGroup(
      title: 'app_updates'.tr(),
      icon: Icons.system_update_rounded,
      isDarkMode: isDarkMode,
      accentColor: accentColor,
      children: [
        Consumer<OTAProvider>(
          builder: (context, otaProvider, child) {
            final info = otaProvider.updateInfo;
            if (!otaProvider.hasUpdate || info == null) {
              return const SizedBox.shrink();
            }
            return _buildUpdateHeroTile(info, isDarkMode, accentColor);
          },
        ),
        Consumer<OTAProvider>(
          builder: (context, otaProvider, child) {
            final isChecking = otaProvider.status == OTAStatus.checking;
            return SettingsItem(
              icon: isChecking
                  ? Icons.sync_rounded
                  : Icons.system_update_alt_rounded,
              title: 'ota_check_for_updates'.tr(),
              showChevron: !isChecking,
              trailing: isChecking
                  ? SizedBox(
                      width: AppDimens.iconMd,
                      height: AppDimens.iconMd,
                      child: CircularProgressIndicator(
                        strokeWidth: AppDimens.progressStroke,
                        color: accentColor,
                      ),
                    )
                  : null,
              onTap: isChecking ? null : _openUpdateScreen,
              isDarkMode: isDarkMode,
              accentColor: accentColor,
            );
          },
        ),
        Consumer<SettingsProvider>(
          builder: (context, settingsProvider, child) {
            return SettingsToggleItem(
              icon: Icons.schedule_rounded,
              title: 'automatic_update_checks'.tr(),
              value: settingsProvider.updateCheckEnabled,
              onChanged: (value) {
                settingsProvider.updateCheckEnabled = value;
              },
              isDarkMode: isDarkMode,
              accentColor: accentColor,
            );
          },
        ),
        Consumer<SettingsProvider>(
          builder: (context, settingsProvider, child) {
            return SettingsItem(
              icon: Icons.alt_route_rounded,
              title: 'update_channel'.tr(),
              showChevron: false,
              trailing: CustomDropdown<String>(
                value: settingsProvider.updateChannel,
                items: const ['stable', 'beta'],
                onChanged: (value) {
                  if (value == null) return;
                  settingsProvider.updateChannel = value;
                  final otaProvider = context.read<OTAProvider>();
                  otaProvider.setUpdateChannel(value);
                  if (settingsProvider.updateCheckEnabled) {
                    otaProvider.checkForUpdates();
                  }
                },
                isDarkMode: isDarkMode,
                accentColor: accentColor,
              ),
              isDarkMode: isDarkMode,
              accentColor: accentColor,
            );
          },
        ),
      ],
    );
  }

  Widget _buildDataAndAboutGroup(bool isDarkMode, Color accentColor) {
    return SettingsGroup(
      title: 'data_and_about'.tr(),
      icon: Icons.info_rounded,
      isDarkMode: isDarkMode,
      accentColor: accentColor,
      children: [
        SettingsItem(
          icon: Icons.swap_horiz_rounded,
          title: 'export_import_settings_title'.tr(),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ExportImportSettingsScreen(),
              ),
            );
          },
          isDarkMode: isDarkMode,
          accentColor: accentColor,
        ),
        SettingsItem(
          icon: Icons.info_rounded,
          title: 'about_musix_card_title'.tr(),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const AboutSettingsScreen(),
              ),
            );
          },
          isDarkMode: isDarkMode,
          accentColor: accentColor,
        ),
      ],
    );
  }

  Widget _buildUpdateHeroTile(
    OTAUpdateInfo info,
    bool isDarkMode,
    Color accentColor,
  ) {
    final mobile = isSettingsImmersiveMobile(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _openUpdateScreen,
        borderRadius: BorderRadius.circular(ImmersiveTokens.buttonRadius),
        splashColor: accentColor.withValues(alpha: 0.12),
        highlightColor: accentColor.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.paddingLg,
            vertical: AppDimens.paddingMd,
          ),
          child: Row(
            children: [
              Container(
                width: AppDimens.buttonSizeLg,
                height: AppDimens.buttonSizeLg,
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
                      ),
                child: const Icon(
                  Icons.system_update_rounded,
                  color: Colors.white,
                  size: AppDimens.iconMd,
                ),
              ),
              const SizedBox(width: AppDimens.spacingMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'update_available_item_title'.tr(
                        args: [info.latestVersion],
                      ),
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLg(
                        isDarkMode: isDarkMode,
                      ).copyWith(fontWeight: AppTextStyles.weightSemiBold),
                    ),
                    const SizedBox(height: AppDimens.spacingXxs),
                    Text(
                      'ota_update_size'.tr(args: [info.size]),
                      style: AppTextStyles.caption(
                        isDarkMode: isDarkMode,
                      ).copyWith(color: ImmersiveTokens.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimens.spacingSm),
              SettingsChevron(isDarkMode: isDarkMode, accentColor: accentColor),
            ],
          ),
        ),
      ),
    );
  }

  void _showFullPlayerBottomSheet(BuildContext context) {
    showImmersiveModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: true,
      builder: (context) => const FullPlayerScreen(),
    );
  }

  void _openUpdateScreen() {
    context.read<OTAProvider>().checkForUpdates(showNoUpdateMessage: true);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const OTAScreen()),
    );
  }

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute(builder: (context) => screen));
  }

  Future<void> _shareApp() async {
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Check out MusiX - Your personal music companion!\nhttps://musix-website.vercel.app/',
        subject: 'MusiX App',
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }
}
