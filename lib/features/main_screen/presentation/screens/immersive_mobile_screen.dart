import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_components.dart';
import '../../../../core/models/ota_model.dart';
import '../../../../core/providers/connectivity_provider.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../home/presentation/screens/immersive_home_screen.dart';
import '../../../library/presentation/screens/immersive_library_screen.dart';
import '../../../ota/data/providers/ota_provider.dart';
import '../../../ota/presentation/widgets/ota_dialog.dart';
import '../../../ota/presentation/widgets/ota_install_dialog.dart';
import '../../../player/presentation/screens/player_ui.dart';
import '../../../podcasts/presentation/screens/podcasts_screen.dart';
import '../../../podcasts/data/providers/podcast_provider.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../search/presentation/screens/immersive_search_screen.dart';
import 'full_player_screen.dart';
import 'package:music_app/core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;

class ImmersiveMobileMainScreen extends StatefulWidget {
  const ImmersiveMobileMainScreen({super.key});

  @override
  State<ImmersiveMobileMainScreen> createState() =>
      _ImmersiveMobileMainScreenState();
}

class _ImmersiveMobileMainScreenState extends State<ImmersiveMobileMainScreen> {
  int _index = 0;
  bool _isBottomSheetOpen = false;
  bool _isFullPlayerSheetOpen = false;
  final Set<Route<dynamic>> _bottomSheetRoutes = {};
  final List<GlobalKey<NavigatorState>> _navKeys = List.generate(
    5,
    (_) => GlobalKey<NavigatorState>(),
  );
  late final List<_BottomSheetVisibilityObserver> _routeObservers =
      List.generate(
        _navKeys.length,
        (_) => _BottomSheetVisibilityObserver(_onBottomSheetVisibilityChanged),
      );
  static const int _searchTabIndex = 4;
  final GlobalKey<ImmersiveSearchScreenState> _searchKey =
      GlobalKey<ImmersiveSearchScreenState>();

  DateTime? _lastBackPressTime;
  OTAProvider? _otaProvider;
  ConnectivityProvider? _connectivityProvider;
  SettingsProvider? _settingsProvider;
  String? _autoDownloadedVersion;
  bool _installPromptShown = false;
  OTAStatus? _lastOtaStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _settingsProvider = context.read<SettingsProvider>();
      _otaProvider = context.read<OTAProvider>();
      _connectivityProvider = context.read<ConnectivityProvider>();
      _lastOtaStatus = _otaProvider!.status;
      _otaProvider!.addListener(_onOtaChanged);
      _connectivityProvider!.addListener(_onOtaChanged);
      if (_settingsProvider!.updateCheckEnabled) {
        _otaProvider!.checkForUpdates();
      }
    });
  }

  @override
  void dispose() {
    _otaProvider?.removeListener(_onOtaChanged);
    _connectivityProvider?.removeListener(_onOtaChanged);
    super.dispose();
  }

  void _onOtaChanged() {
    final ota = _otaProvider;
    final settings = _settingsProvider;
    final connectivity = _connectivityProvider;
    if (ota == null || settings == null || connectivity == null) return;

    final info = ota.updateInfo;
    final networkAllowsAutoDownload =
        !settings.wifiOnlyDownloads || connectivity.isWifiConnected;

    if (settings.updateCheckEnabled &&
        ota.status == OTAStatus.updateAvailable &&
        info != null &&
        networkAllowsAutoDownload &&
        (info.latestVersion != _autoDownloadedVersion ||
            ota.hasPartialOnDisk)) {
      _autoDownloadedVersion = info.latestVersion;
      unawaited(ota.startBackgroundDownload());
      if (!ota.isUpdateUIShown) ota.setUpdateUIShown(true);
    }

    if (ota.status == OTAStatus.downloaded &&
        _lastOtaStatus != OTAStatus.downloaded &&
        !ota.isOTAScreenActive &&
        !_installPromptShown) {
      _installPromptShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) OTAInstallDialog.show(context);
      });
    }

    if (ota.status != OTAStatus.downloaded) _installPromptShown = false;
    _lastOtaStatus = ota.status;
  }

  void _selectTab(int index) {
    if (index == _index) {
      _navKeys[index].currentState?.popUntil((route) => route.isFirst);
      if (index == _searchTabIndex) _searchKey.currentState?.resetSearch();
      return;
    }
    if (_index == _searchTabIndex && index != _searchTabIndex) {
      _searchKey.currentState?.resetSearch();
    }
    setState(() => _index = index);
  }

  Widget _tabNavigator(int index, Widget child) {
    return Navigator(
      key: _navKeys[index],
      observers: [_routeObservers[index]],
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => child),
    );
  }

  void _onBottomSheetVisibilityChanged(Route<dynamic> route, bool isOpen) {
    if (isOpen) {
      _bottomSheetRoutes.add(route);
    } else {
      _bottomSheetRoutes.remove(route);
    }

    final isAnySheetOpen =
        _bottomSheetRoutes.isNotEmpty || _isFullPlayerSheetOpen;
    if (mounted && isAnySheetOpen != _isBottomSheetOpen) {
      setState(() => _isBottomSheetOpen = isAnySheetOpen);
    }
  }

  Future<void> _showFullPlayerBottomSheet(BuildContext context) async {
    if (!mounted) return;
    setState(() {
      _isFullPlayerSheetOpen = true;
      _isBottomSheetOpen = true;
    });

    try {
      await showImmersiveModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        enableDrag: true,
        builder: (context) => const FullPlayerScreen(),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isFullPlayerSheetOpen = false;
          _isBottomSheetOpen = _bottomSheetRoutes.isNotEmpty;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final navigator = _navKeys[_index].currentState;
        if (navigator != null && navigator.canPop()) {
          navigator.pop();
          return;
        }
        if (_index != 0) {
          setState(() => _index = 0);
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressTime == null ||
            now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          AppSnackBar.showInfo(context, 'Press back again to exit');
          return;
        }
        SystemNavigator.pop();
      },
      child: Consumer<OTAProvider>(
        builder: (context, otaProvider, child) {
          if (otaProvider.status == OTAStatus.updateAvailable &&
              otaProvider.updateInfo != null &&
              !otaProvider.isUpdateUIShown &&
              !otaProvider.isOTAScreenActive) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              otaProvider.setUpdateUIShown(true);
              OTADialog.show(context, otaProvider.updateInfo!);
            });
          }

          final hasPlayer = context.select<PlayerProvider, bool>(
            (p) =>
                p.currentSong != null ||
                p.lastPlayedSong != null ||
                p.currentLocalSong != null,
          );
          final isPodcastPlayerOpen = context.select<PodcastProvider, bool>(
            (p) => p.isPlayerSheetOpen,
          );
          final isSearchKeyboardOpen =
              _index == _searchTabIndex &&
              MediaQuery.viewInsetsOf(context).bottom > 0;

          return Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: IndexedStack(
              index: _index,
              children: [
                _tabNavigator(0, const ImmersiveHomeScreen()),
                _tabNavigator(1, const ImmersiveLibraryScreen()),
                _tabNavigator(2, const PodcastsScreen()),
                _tabNavigator(3, const ProfileScreen(embedded: true)),
                _tabNavigator(
                  _searchTabIndex,
                  ImmersiveSearchScreen(
                    key: _searchKey,
                    isKeyboardOpen: isSearchKeyboardOpen,
                  ),
                ),
              ],
            ),
            bottomNavigationBar:
                _isBottomSheetOpen ||
                    isPodcastPlayerOpen ||
                    isSearchKeyboardOpen
                ? null
                : ImmersiveBottomChrome(
                    index: _index,
                    onChanged: _selectTab,
                    homeLabel: 'home'.tr(),
                    libraryLabel: 'library'.tr(),
                    podcastsLabel: 'podcasts'.tr(),
                    profileLabel: 'profile'.tr(),
                    searchLabel: 'search'.tr(),
                    miniPlayer: hasPlayer && !isPodcastPlayerOpen
                        ? PlayerUI(
                            showFullScreen: false,
                            isEmbedded: true,
                            provideGlass: false,
                            onMinimize: () {},
                            onExpand: () => _showFullPlayerBottomSheet(context),
                          )
                        : null,
                    onExpandPlayer: () => _showFullPlayerBottomSheet(context),
                  ),
          );
        },
      ),
    );
  }
}

class _BottomSheetVisibilityObserver extends NavigatorObserver {
  _BottomSheetVisibilityObserver(this.onChanged);

  final void Function(Route<dynamic> route, bool isOpen) onChanged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is ModalBottomSheetRoute) onChanged(route, true);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged(route, false);
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged(route, false);
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) onChanged(oldRoute, false);
    if (newRoute is ModalBottomSheetRoute) onChanged(newRoute, true);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}
