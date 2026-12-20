import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/immersive/immersive_liquid_glass.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/connectivity_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/services/download_notification_service.dart';
import '../../../../shared/components/app_snackbar.dart';
import 'favorite_artist_onboarding_screen.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  late PageController _pageController;
  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

  int _currentPage = 0;

  final List<IntroPage> _pages = [
    const IntroPage(
      title: 'Your sound, in one place',
      subtitle: 'Music for every version of you.',
      svgAsset: 'assets/images/intro_ai_music.svg',
      iconColor: Color(0xFF6366F1),
      icon: Icons.headphones_rounded,
    ),
    const IntroPage(
      title: 'Find your next favorite',
      subtitle: 'Explore artists, albums, and playlists.',
      svgAsset: 'assets/images/intro_discover.svg',
      iconColor: Color(0xFF10B981),
      icon: Icons.travel_explore_rounded,
    ),
    const IntroPage(
      title: 'Take it with you',
      subtitle: 'Download music and keep listening offline.',
      svgAsset: 'assets/images/intro_download.svg',
      iconColor: Color(0xFFf59E0B),
      icon: Icons.download_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _pageController = PageController();
  }

  void _initializeAnimations() {
    _slideController = AnimationController(
      vsync: this,
      duration: AppDimens.animSmooth,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );
    _slideController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Widget _buildMobileContent(
    BuildContext context,
    IntroPage page,
    BoxConstraints constraints,
  ) {
    final h = constraints.maxHeight;
    final w = constraints.maxWidth;
    final double cardSize = (h * 0.38)
        .clamp(170.0, math.min(w * 0.82, 280.0))
        .toDouble();
    final reduceEffects = context
        .watch<SettingsProvider>()
        .reduceEffectsEnabled;
    const List<double> waveform = [10, 18, 30, 20, 38, 24, 34, 16, 26, 12];

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ImmersiveLiquidGlass(
          reduceEffects: reduceEffects,
          borderRadius: BorderRadius.circular(36),
          tint: Colors.white.withValues(alpha: 0.08),
          child: SizedBox(
            width: cardSize,
            height: cardSize * 1.08,
            child: Stack(
              children: [
                Positioned(
                  top: 20,
                  left: 20,
                  child: Text(
                    '${(_currentPage + 1).toString().padLeft(2, '0')} / ${_pages.length.toString().padLeft(2, '0')}',
                    style: ImmersiveTokens.caption.copyWith(
                      color: ImmersiveTokens.textTertiary,
                      letterSpacing: 1.4,
                    ),
                  ),
                ),
                Center(
                  child: Container(
                    width: cardSize * 0.58,
                    height: cardSize * 0.58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.04),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Icon(
                      page.icon,
                      size: cardSize * 0.28,
                      color: Colors.white,
                    ),
                  ),
                ),
                Positioned(
                  left: 28,
                  right: 28,
                  bottom: 24,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var index = 0; index < waveform.length; index++)
                        Container(
                          width: 3,
                          height:
                              waveform[(index + _currentPage * 2) %
                                  waveform.length],
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(
                              alpha: index % 3 == 0 ? 0.9 : 0.48,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: (h * 0.07).clamp(24.0, 44.0)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            children: [
              Text(
                page.title,
                style: ImmersiveTokens.largeTitle.copyWith(
                  fontSize: 34,
                  height: 1.1,
                  letterSpacing: -1.2,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                page.subtitle,
                style: ImmersiveTokens.body.copyWith(
                  color: ImmersiveTokens.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopLayout(BuildContext context, Size size) {
    final page = _pages[_currentPage];
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: AnimatedContainer(
            duration: AppDimens.animSmooth,
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  page.iconColor.withValues(alpha: 0.30),
                  page.iconColor.withValues(alpha: 0.08),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() => _currentPage = index);
                _slideController.forward(from: 0);
              },
              itemCount: _pages.length,
              itemBuilder: (context, index) {
                return SlideTransition(
                  position: _slideAnimation,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppDimens.spacing5Xl),
                      child: SvgPicture.asset(
                        _pages[index].svgAsset,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        Expanded(
          flex: 4,
          child: Container(
            color: theme.scaffoldBackgroundColor,
            padding: const EdgeInsets.symmetric(
              horizontal: 48.0,
              vertical: 32.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: TextButton(
                    onPressed: _startSetup,
                    child: Text(
                      'Skip',
                      style: AppTextStyles.subtitle(
                        isDarkMode: theme.brightness == Brightness.dark,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.65,
                        ),
                      ),
                    ),
                  ),
                ),

                const Spacer(),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: page.iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppDimens.radiusXs * 4),
                  ),
                  child: Text(
                    '${_currentPage + 1} of ${_pages.length}',
                    style: AppTextStyles.subtitle(
                      isDarkMode: false,
                      color: page.iconColor,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  page.title,
                  style: AppTextStyles.hero(
                    isDarkMode: theme.brightness == Brightness.dark,
                    color: theme.colorScheme.onSurface,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  page.subtitle,
                  style: AppTextStyles.display(
                    isDarkMode: false,
                    color: page.iconColor,
                  ),
                ),

                const Spacer(),

                Row(
                  children: List.generate(_pages.length, (index) {
                    return AnimatedContainer(
                      duration: AppDimens.animDefault,
                      margin: const EdgeInsets.only(right: AppDimens.spacingXs),
                      height: AppDimens.spacingSm,
                      width: _currentPage == index
                          ? AppDimens.spacingXxl
                          : AppDimens.spacingSm,
                      decoration: BoxDecoration(
                        color: _currentPage == index
                            ? page.iconColor
                            : const Color(0xFFE5E7EB),
                        borderRadius: BorderRadius.circular(AppDimens.radiusXs),
                      ),
                    );
                  }),
                ),

                const SizedBox(height: 24),

                Row(
                  children: [
                    if (_currentPage > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _previousPage,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: page.iconColor,
                              width: AppDimens.dividerHeight,
                            ),
                            minimumSize: const Size(
                              double.infinity,
                              AppDimens.buttonSizeDefault,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusLg,
                              ),
                            ),
                          ),
                          child: Text(
                            'Previous',
                            style: AppTextStyles.subtitle(
                              isDarkMode: false,
                              color: page.iconColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _nextPage,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: page.iconColor,
                          minimumSize: const Size(
                            double.infinity,
                            AppDimens.buttonSizeDefault,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusLg,
                            ),
                          ),
                          elevation: AppDimens.elevationNone,
                        ),
                        child: Text(
                          _currentPage == _pages.length - 1
                              ? 'Get Started'
                              : 'Next',
                          style: AppTextStyles.subtitle(
                            isDarkMode: false,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: AppDimens.animSmooth,
        curve: Curves.easeInOut,
      );
    } else {
      _startSetup();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: AppDimens.animSmooth,
        curve: Curves.easeInOut,
      );
    }
  }

  void _startSetup() async {
    final connectivityProvider = Provider.of<ConnectivityProvider>(
      context,
      listen: false,
    );

    if (!connectivityProvider.hasInternet) {
      AppSnackBar.showError(context, 'no_internet_setup_blocked'.tr());
      return;
    }

    await _completeSetup();
  }

  Future<void> _completeSetup() async {
    // Asked here rather than at startup: there is now a UI behind the dialog,
    // and the user has just finished choosing settings, so the ask makes sense.
    // Declining is fine and never blocks the rest of setup.
    await DownloadNotificationService().requestNotificationPermission();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => FadeTransition(
          opacity: animation,
          child: const FavoriteArtistOnboardingScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: size.width < 600
          ? Colors.black
          : Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth > 720;

            if (isDesktop) {
              return _buildDesktopLayout(context, size);
            }

            final horizontalPadding = (size.width * 0.06)
                .clamp(18.0, 32.0)
                .toDouble();

            return ColoredBox(
              color: Colors.black,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      8,
                      horizontalPadding,
                      0,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'MUSIX',
                          style: ImmersiveTokens.bodyStrong.copyWith(
                            letterSpacing: 2,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _startSetup,
                          child: Text(
                            'Skip',
                            style: ImmersiveTokens.subhead.copyWith(
                              color: ImmersiveTokens.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (index) {
                        setState(() => _currentPage = index);
                        _slideController.forward(from: 0);
                      },
                      itemCount: _pages.length,
                      itemBuilder: (context, index) {
                        return SlideTransition(
                          position: _slideAnimation,
                          child: LayoutBuilder(
                            builder: (context, innerConstraints) => Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontalPadding,
                              ),
                              child: _buildMobileContent(
                                context,
                                _pages[index],
                                innerConstraints,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      8,
                      horizontalPadding,
                      (size.height * 0.025).clamp(14.0, 24.0).toDouble(),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_pages.length, (index) {
                            final selected = _currentPage == index;
                            return AnimatedContainer(
                              duration: AppDimens.animDefault,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: selected ? 22 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF454545),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            if (_currentPage > 0) ...[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _previousPage,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(54),
                                    side: const BorderSide(
                                      color: Color(0xFF444444),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: const Text('Back'),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: FilledButton(
                                onPressed: _nextPage,
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.black,
                                  minimumSize: const Size.fromHeight(54),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  _currentPage == _pages.length - 1
                                      ? 'Get started'
                                      : 'Continue',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class IntroPage {
  final String title;
  final String subtitle;
  final String svgAsset;
  final Color iconColor;
  final IconData icon;

  const IntroPage({
    required this.title,
    required this.subtitle,
    required this.svgAsset,
    required this.iconColor,
    required this.icon,
  });
}
