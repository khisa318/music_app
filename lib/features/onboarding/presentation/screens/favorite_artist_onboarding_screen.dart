import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dart_ytmusic_api/yt_music.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';

import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/providers/favorite_artist_provider.dart';
import '../../../../core/services/settings_storage_service.dart';
import '../../../../shared/components/app_snackbar.dart';
import '../../../main_screen/router/display_route.dart';

class FavoriteArtistOnboardingScreen extends StatefulWidget {
  const FavoriteArtistOnboardingScreen({super.key});

  @override
  State<FavoriteArtistOnboardingScreen> createState() =>
      _FavoriteArtistOnboardingScreenState();
}

class _FavoriteArtistOnboardingScreenState
    extends State<FavoriteArtistOnboardingScreen> {
  final YTMusic _ytMusic = GetIt.I<YTMusic>();
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _results = [];
  Timer? _debounce;
  Future<void>? _initialization;
  String? _initializationError;
  int _searchGeneration = 0;
  bool _isLoading = false;
  bool _isFinishing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialization = _ytMusic.initialize().then(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        _initializationError = error.toString();
        if (mounted) setState(() => _error = _initializationError);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<FavoriteArtistProvider>().loadFavoriteArtists();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_searchArtists(query.trim()));
    });
  }

  Future<void> _searchArtists(String query) async {
    final generation = ++_searchGeneration;
    if (query.isEmpty) {
      setState(() {
        _results = [];
        _error = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await _initialization;
      if (_initializationError != null) {
        throw StateError(_initializationError!);
      }
      final results = await _ytMusic.searchArtists(query);
      if (!mounted || generation != _searchGeneration) return;
      setState(() => _results = results);
    } catch (error) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _results = [];
        _error = error.toString();
      });
    } finally {
      if (mounted && generation == _searchGeneration) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _artistId(dynamic artist) => (artist.artistId ?? '').toString();

  String _artistName(dynamic artist) => (artist.name ?? '').toString();

  String _artistThumbnail(dynamic artist) {
    try {
      final thumbnails = artist.thumbnails;
      if (thumbnails is List && thumbnails.isNotEmpty) {
        return (thumbnails.last.url ?? '').toString();
      }
    } catch (_) {}
    return '';
  }

  Future<void> _toggleArtist(dynamic artist) async {
    try {
      await context.read<FavoriteArtistProvider>().toggleFavorite(artist);
    } catch (error) {
      if (!mounted) return;
      AppSnackBar.showError(context, error.toString());
    }
  }

  Future<void> _finishOnboarding() async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);

    try {
      final box = await SettingsStorageService.getBox();
      await box.put('first_time', false);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainScreen()),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFinishing = false);
      AppSnackBar.showError(context, 'setup_error'.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoriteArtistProvider>();
    final selectedIds = favorites.favoriteArtists
        .map((artist) => artist['artistId']?.toString() ?? '')
        .toSet();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('choose_favorite_artists'.tr()),
        actions: [
          TextButton(
            onPressed: _isFinishing ? null : _finishOnboarding,
            child: Text(
              'skip'.tr(),
              style: const TextStyle(color: ImmersiveTokens.textSecondary),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'choose_favorite_artists_subtitle'.tr(),
                    style: ImmersiveTokens.subhead.copyWith(
                      color: ImmersiveTokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: ImmersiveTokens.body,
                    cursorColor: Colors.white,
                    decoration: InputDecoration(
                      hintText: 'search_artists'.tr(),
                      hintStyle: ImmersiveTokens.subhead.copyWith(
                        color: ImmersiveTokens.textTertiary,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: ImmersiveTokens.textSecondary,
                      ),
                      filled: true,
                      fillColor: const Color(0xFF111111),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: ImmersiveTokens.separator,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: ImmersiveTokens.separator,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Colors.white54),
                      ),
                    ),
                  ),
                  if (selectedIds.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'selected_artists_count'.tr(
                        args: [selectedIds.length.toString()],
                      ),
                      style: ImmersiveTokens.caption.copyWith(
                        color: ImmersiveTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white70,
                        strokeWidth: 2,
                      ),
                    )
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'error_searching_artists'.tr(),
                          textAlign: TextAlign.center,
                          style: ImmersiveTokens.subhead.copyWith(
                            color: ImmersiveTokens.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : _results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'search_artists_to_start'.tr(),
                          textAlign: TextAlign.center,
                          style: ImmersiveTokens.subhead.copyWith(
                            color: ImmersiveTokens.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        20,
                        8,
                        20,
                        20,
                      ),
                      itemCount: _results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final artist = _results[index];
                        final artistId = _artistId(artist);
                        final name = _artistName(artist);
                        final thumbnail = _artistThumbnail(artist);
                        final isSelected = selectedIds.contains(artistId);

                        return Material(
                          color: const Color(0xFF111111),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: artistId.isEmpty
                                ? null
                                : () => unawaited(_toggleArtist(artist)),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: thumbnail.isEmpty
                                        ? const SizedBox(
                                            width: 52,
                                            height: 52,
                                            child: ColoredBox(
                                              color: Color(0xFF222222),
                                              child: Icon(
                                                Icons.person_rounded,
                                                color: Colors.white70,
                                              ),
                                            ),
                                          )
                                        : CachedNetworkImage(
                                            imageUrl: thumbnail,
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, _, _) =>
                                                const SizedBox(
                                                  width: 52,
                                                  height: 52,
                                                  child: ColoredBox(
                                                    color: Color(0xFF222222),
                                                    child: Icon(
                                                      Icons.person_rounded,
                                                      color: Colors.white70,
                                                    ),
                                                  ),
                                                ),
                                          ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ImmersiveTokens.bodyStrong,
                                    ),
                                  ),
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.add_circle_outline_rounded,
                                    color: isSelected
                                        ? Colors.white
                                        : ImmersiveTokens.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isFinishing ? null : _finishOnboarding,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isFinishing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : Text('continue'.tr()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
