import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/immersive/immersive_tokens.dart';
import '../../../../core/models/song_model.dart';
import '../../../../core/providers/player_provider.dart';
import '../../../../core/providers/queued_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/content_router.dart';
import '../../../../core/widgets/category_grid_tile.dart';
import '../../../../shared/components/songs_options_bottomsheet.dart';
import '../../../home/presentation/widgets/immersive_home_widgets.dart';
import '../../data/search_screen_services.dart';
import '../../data/voice_search_service.dart';
import '../widgets/immersive_search_widgets.dart';
import '../widgets/voice_search_overlay.dart';
import 'package:music_app/core/widgets/glass_modal.dart'
    show showImmersiveModalBottomSheet;

class _ImmersiveVideoSong {
  _ImmersiveVideoSong(this.video);

  final dynamic video;

  String get videoId => video.id.value.toString();

  String get name => video.title.toString();

  dynamic get artist => _ImmersiveVideoArtist(
    video.author?.toString() ?? '',
    video.channelId?.value?.toString() ?? '',
  );

  List<_ImmersiveVideoThumbnail> get thumbnails => [
    _ImmersiveVideoThumbnail(video.thumbnails.highResUrl),
  ];

  int get duration {
    try {
      return video.duration?.inSeconds ?? 0;
    } catch (_) {
      return 0;
    }
  }
}

class _ImmersiveVideoArtist {
  const _ImmersiveVideoArtist(this.name, this.artistId);

  final String name;
  final String artistId;
}

class _ImmersiveVideoThumbnail {
  const _ImmersiveVideoThumbnail(this.url);

  final String url;
}

class ImmersiveSearchScreen extends StatefulWidget {
  const ImmersiveSearchScreen({super.key, this.isKeyboardOpen = false});

  /// Provided by the mobile shell, which reads the real keyboard inset before
  /// its Scaffold consumes it. Reading it here would always see zero while the
  /// keyboard is open and leave the hidden dock's clearance on screen.
  final bool isKeyboardOpen;

  @override
  State<ImmersiveSearchScreen> createState() => ImmersiveSearchScreenState();
}

class ImmersiveSearchScreenState extends State<ImmersiveSearchScreen>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final SearchScreenServices _services = SearchScreenServices();
  final VoiceSearchService _voiceSearchService = VoiceSearchService();

  SearchMode _mode = SearchMode.youtubeMusic;
  bool _showVoiceOverlay = false;
  bool _showSuggestions = false;
  bool _isLoading = false;
  bool _isLoadingSuggestions = false;
  bool _hasError = false;
  bool _keyboardOpen = false;
  String _errorMessage = '';

  List<String> _history = [];
  List<String> _suggestions = [];
  List<dynamic> _quickSongs = [];
  Map<String, List<dynamic>> _results = const {
    'Songs': [],
    'Albums': [],
    'Artists': [],
    'Playlists': [],
    'Videos': [],
  };

  Timer? _debounceTimer;
  int _suggestionRequestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _keyboardOpen = _readKeyboardOpen();
    _loadHistory();
  }

  bool _readKeyboardOpen() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return false;
    final view = views.first;
    return view.viewInsets.bottom / view.devicePixelRatio > 0;
  }

  @override
  void didChangeMetrics() {
    final open = _readKeyboardOpen();
    if (open != _keyboardOpen && mounted) {
      setState(() => _keyboardOpen = open);
    }
    super.didChangeMetrics();
  }

  void resetSearch() {
    if (!mounted) return;
    _focusNode.unfocus();
    _clearSearch();
  }

  Future<void> _loadHistory() async {
    try {
      final history = await _services.loadSearchHistory();
      if (!mounted) return;
      setState(() => _history = history);
    } catch (_) {}
  }

  void _onTextChanged(String value) {
    _debounceTimer?.cancel();
    final requestId = ++_suggestionRequestId;

    final query = value.trim();
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _showSuggestions = false;
          _isLoading = false;
          _isLoadingSuggestions = false;
          _hasError = false;
          _suggestions = [];
          _quickSongs = [];
          _results = const {
            'Songs': [],
            'Albums': [],
            'Artists': [],
            'Playlists': [],
            'Videos': [],
          };
        });
      }
      return;
    }

    final mode = _mode;
    setState(() {
      _showSuggestions = true;
      _isLoading = false;
      _isLoadingSuggestions = true;
      _hasError = false;
      _suggestions = [];
      _quickSongs = [];
    });

    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(_loadSuggestions(query, mode, requestId));
    });
  }

  Future<void> _loadSuggestions(
    String query,
    SearchMode mode,
    int requestId,
  ) async {
    final suggestions = await _services.fetchSearchSuggestions(query, mode);
    final quickSongs = mode == SearchMode.youtubeMusic
        ? await _services.fetchQuickSongs(query)
        : <dynamic>[];

    if (!mounted || requestId != _suggestionRequestId) return;
    setState(() {
      _suggestions = suggestions;
      _quickSongs = quickSongs;
      _isLoadingSuggestions = false;
    });
  }

  Future<void> _performSearch(String value) async {
    final query = value.trim();
    if (query.isEmpty) return;

    _debounceTimer?.cancel();
    _suggestionRequestId++;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _isLoadingSuggestions = false;
        _hasError = false;
        _errorMessage = '';
        _showSuggestions = false;
        _suggestions = [];
        _quickSongs = [];
      });
    }

    try {
      final results = await _services.performSearch(query, _mode);
      final history = await _services.addToSearchHistory(_history, query);

      if (!mounted) return;
      setState(() {
        _results = results;
        _history = history;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'search_failed'.tr();
      });
    }
  }

  Future<void> _onSubmitted(String value) async {
    _focusNode.unfocus();
    await _performSearch(value);
  }

  void _changeMode(int index) {
    final mode = index == 0 ? SearchMode.youtubeMusic : SearchMode.youtube;
    if (mode == _mode) return;

    _debounceTimer?.cancel();
    _suggestionRequestId++;
    final query = _controller.text.trim();
    final refreshSuggestions = _showSuggestions && query.isNotEmpty;

    setState(() {
      _mode = mode;
      _isLoadingSuggestions = false;
      _suggestions = [];
      _quickSongs = [];
      _results = const {
        'Songs': [],
        'Albums': [],
        'Artists': [],
        'Playlists': [],
        'Videos': [],
      };
      _hasError = false;
    });

    if (refreshSuggestions) {
      _onTextChanged(query);
    } else if (query.isNotEmpty) {
      unawaited(_performSearch(query));
    }
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _suggestionRequestId++;
    _controller.clear();
    setState(() {
      _suggestions = [];
      _quickSongs = [];
      _results = const {
        'Songs': [],
        'Albums': [],
        'Artists': [],
        'Playlists': [],
        'Videos': [],
      };
      _showSuggestions = false;
      _isLoading = false;
      _isLoadingSuggestions = false;
      _hasError = false;
    });
  }

  Future<void> _removeHistoryAt(int index) async {
    if (index >= _history.length) return;
    final history = await _services.removeFromSearchHistory(
      _history,
      _history[index],
    );
    if (!mounted) return;
    setState(() => _history = history);
  }

  Future<void> _clearHistory() async {
    await _services.clearSearchHistory();
    if (!mounted) return;
    setState(() => _history = []);
  }

  Future<void> _useQuery(String query) async {
    _focusNode.unfocus();
    _controller.text = query;
    await _performSearch(query);
  }

  Future<void> _play(dynamic item) async {
    _focusNode.unfocus();

    final playerProvider = context.read<PlayerProvider>();
    final queueProvider = context.read<QueueProvider>();

    try {
      await _services.playSong(item, playerProvider, queueProvider);
    } catch (_) {}
  }

  void _openContent(dynamic item) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ContentRouter(content: item)));
  }

  void _showSongOptions(dynamic song) {
    final SongInfo songInfo;
    try {
      songInfo = _services.songInfoFromResult(song);
    } catch (_) {
      return;
    }
    if (songInfo.videoId.isEmpty) return;

    showImmersiveModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SafeArea(
        top: false,
        child: SongOptionsBottomSheet(
          song: songInfo,
          isDarkMode: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }

  Future<void> _startVoiceSearch() async {
    _focusNode.unfocus();
    setState(() => _showVoiceOverlay = true);

    try {
      await _voiceSearchService.startListening(
        onResult: (recognizedText) {
          if (!mounted) return;
          final text = recognizedText.trim();
          setState(() => _showVoiceOverlay = false);
          if (text.isEmpty) return;
          _controller.text = text;
          unawaited(_performSearch(text));
        },
        onPartialResult: (_) {},
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _showVoiceOverlay = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.read<SettingsProvider>().accentColor;
    final isKeyboardOpen = widget.isKeyboardOpen || _keyboardOpen;
    final playingSongId = context.select<PlayerProvider, String?>(
      (provider) => provider.currentSong?.videoId,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    ImmersiveTokens.gutter,
                    12,
                    ImmersiveTokens.gutter,
                    10,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'search'.tr(),
                      style: ImmersiveTokens.largeTitle,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ImmersiveTokens.gutter,
                  ),
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, value, _) {
                      return ImmersiveSearchField(
                        controller: _controller,
                        focusNode: _focusNode,
                        hint: 'search_hint'.tr(),
                        onChanged: _onTextChanged,
                        onSubmitted: _onSubmitted,
                        onClear: _clearSearch,
                        onVoice: _startVoiceSearch,
                        modeLabels: ['youtube_music'.tr(), 'youtube'.tr()],
                        selectedMode: _mode == SearchMode.youtubeMusic ? 0 : 1,
                        onModeChanged: _changeMode,
                      );
                    },
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: accent,
                    onRefresh: () async {
                      final query = _controller.text.trim();
                      if (query.isNotEmpty) await _performSearch(query);
                    },
                    child: _buildBody(
                      playingSongId,
                      bottomPadding: isKeyboardOpen
                          ? MediaQuery.viewInsetsOf(context).bottom
                          : ImmersiveTokens.bottomChrome +
                                MediaQuery.paddingOf(context).bottom,
                    ),
                  ),
                ),
              ],
            ),
            if (_showVoiceOverlay)
              VoiceSearchOverlay(
                voiceSearchService: _voiceSearchService,
                accentColor: accent,
                isDarkMode: Theme.of(context).brightness == Brightness.dark,
                onClose: () => setState(() => _showVoiceOverlay = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(String? playingSongId, {double bottomPadding = 0}) {
    if (_isLoading) {
      return ListView(
        padding: EdgeInsets.only(bottom: bottomPadding),
        children: [
          ImmersiveHomeStateView(
            type: ImmersiveHomeStateType.loading,
            message: 'searching'.tr(),
          ),
        ],
      );
    }

    if (_hasError) {
      return ListView(
        padding: EdgeInsets.only(bottom: bottomPadding),
        children: [
          ImmersiveHomeStateView(
            type: ImmersiveHomeStateType.error,
            message: _errorMessage,
            onRetry: () => _performSearch(_controller.text),
          ),
        ],
      );
    }

    final query = _controller.text.trim();
    if (query.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: bottomPadding),
        children: _buildDiscoverySections(),
      );
    }

    if (_showSuggestions) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: bottomPadding),
        children: _buildSuggestionSections(playingSongId),
      );
    }

    final sections = _buildResultSections(playingSongId);
    if (sections.isEmpty) {
      return ListView(
        padding: EdgeInsets.only(bottom: bottomPadding),
        children: [
          ImmersiveSearchEmptyState(
            query: query,
            title: 'no_results'.tr(),
            description: 'try_another_search'.tr(),
            clearLabel: 'clear_search'.tr(),
            onClear: _clearSearch,
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottomPadding),
      children: sections,
    );
  }

  List<Widget> _buildDiscoverySections() {
    final sections = <Widget>[];

    if (_history.isNotEmpty) {
      sections.add(
        _sectionTitle(
          'recent_searches'.tr(),
          action: TextButton(
            onPressed: _clearHistory,
            child: Text(
              'clear_all'.tr(),
              style: ImmersiveTokens.caption.copyWith(
                color: _accentOf(context),
              ),
            ),
          ),
        ),
      );
      sections.add(
        ImmersiveSearchChipRow(
          labels: _history,
          icons: List<IconData>.filled(_history.length, Icons.history_rounded),
          onSelected: (index) => _useQuery(_history[index]),
          onRemoved: _removeHistoryAt,
          removeTooltip: 'remove_recent_search'.tr(),
        ),
      );
    }

    final topQueries = _history.take(4).toList(growable: true);
    if (topQueries.isEmpty) {
      topQueries.addAll(const [
        'pop music',
        'rock music',
        'jazz music',
        'kpop music',
      ]);
    }

    sections.add(_sectionTitle('top_searches'.tr()));
    sections.add(
      ImmersiveSearchChipRow(
        labels: topQueries,
        onSelected: (index) => _useQuery(topQueries[index]),
      ),
    );

    sections.add(_sectionTitle('browse_genres'.tr()));
    sections.add(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimens.paddingLg),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 620 ? 4 : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: immersiveSearchCategories.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: AppDimens.spacingMd,
                crossAxisSpacing: AppDimens.spacingMd,
                mainAxisExtent: 96,
              ),
              itemBuilder: (context, index) {
                final category = immersiveSearchCategories[index];
                return CategoryGridTile(
                  title: category.label,
                  icon: category.icon,
                  onTap: () => _useQuery(category.query),
                );
              },
            );
          },
        ),
      ),
    );

    return sections;
  }

  List<Widget> _buildSuggestionSections(String? playingSongId) {
    final sections = <Widget>[];

    if (_suggestions.isNotEmpty) {
      sections.add(_sectionTitle('suggestions'.tr()));
      for (final suggestion in _suggestions) {
        sections.add(
          ImmersiveSearchResultRow(
            title: suggestion,
            subtitle: '',
            imageUrl: '',
            onTap: () => _useQuery(suggestion),
          ),
        );
      }
    }

    if (_mode == SearchMode.youtubeMusic && _quickSongs.isNotEmpty) {
      sections.add(_sectionTitle('quick_results'.tr()));
      for (final song in _quickSongs) {
        sections.add(
          ImmersiveSearchResultRow(
            title: _titleOf(song),
            subtitle: _subtitleOf(song),
            imageUrl: _thumbnailOf(song),
            isPlaying: playingSongId == _idOf(song),
            onTap: () => _play(song),
            onLongPress: () => _showSongOptions(song),
          ),
        );
      }
    }

    if (sections.isEmpty) {
      sections.add(
        ImmersiveHomeStateView(
          type: _isLoadingSuggestions
              ? ImmersiveHomeStateType.loading
              : ImmersiveHomeStateType.empty,
          message: _isLoadingSuggestions
              ? 'searching_suggestions'.tr()
              : 'no_search_suggestions'.tr(),
        ),
      );
    }

    return sections;
  }

  List<Widget> _buildResultSections(String? playingSongId) {
    final sections = <Widget>[];

    final songs = _results['Songs'] ?? [];
    if (songs.isNotEmpty) {
      sections.add(_sectionTitle('songs'.tr()));
      for (final song in songs) {
        sections.add(
          ImmersiveSearchResultRow(
            title: _titleOf(song),
            subtitle: _subtitleOf(song),
            imageUrl: _thumbnailOf(song),
            isPlaying: playingSongId == _idOf(song),
            onTap: () => _play(song),
            onLongPress: () => _showSongOptions(song),
          ),
        );
      }
    }

    final albums = _results['Albums'] ?? [];
    if (albums.isNotEmpty) {
      sections.add(
        ImmersiveHomeShelf(
          title: 'albums'.tr(),
          cards: [
            for (final album in albums)
              ImmersiveHomeCard(
                title: _titleOf(album),
                subtitle: _subtitleOf(album),
                imageUrl: _thumbnailOf(album),
                onTap: () => _openContent(album),
              ),
          ],
        ),
      );
    }

    final artists = _results['Artists'] ?? [];
    if (artists.isNotEmpty) {
      sections.add(
        ImmersiveHomeShelf(
          title: 'artists'.tr(),
          circularArtwork: true,
          cards: [
            for (final artist in artists)
              ImmersiveHomeCard(
                title: _titleOf(artist),
                subtitle: 'artist'.tr(),
                imageUrl: _thumbnailOf(artist),
                isArtist: true,
                onTap: () => _openContent(artist),
              ),
          ],
        ),
      );
    }

    final playlists = _results['Playlists'] ?? [];
    if (playlists.isNotEmpty) {
      sections.add(
        ImmersiveHomeShelf(
          title: 'playlists'.tr(),
          cards: [
            for (final playlist in playlists)
              ImmersiveHomeCard(
                title: _titleOf(playlist),
                subtitle: _subtitleOf(playlist),
                imageUrl: _thumbnailOf(playlist),
                onTap: () => _openContent(playlist),
              ),
          ],
        ),
      );
    }

    final videos = _results['Videos'] ?? [];
    if (videos.isNotEmpty) {
      sections.add(_sectionTitle('videos'.tr()));
      for (final video in videos) {
        final song = _ImmersiveVideoSong(video);
        sections.add(
          ImmersiveSearchResultRow(
            title: song.name,
            subtitle: song.artist.name,
            imageUrl: _thumbnailOf(song),
            isPlaying: playingSongId == song.videoId,
            onTap: () => _play(song),
            onLongPress: () => _showSongOptions(song),
          ),
        );
      }
    }

    return sections;
  }

  Widget _sectionTitle(String title, {Widget? action}) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        ImmersiveTokens.gutter,
        18,
        ImmersiveTokens.gutter,
        8,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: ImmersiveTokens.title)),
          ?action,
        ],
      ),
    );
  }

  String _titleOf(dynamic item) {
    try {
      final name = item?.name;
      if (name != null) return name.toString();
    } catch (_) {}

    try {
      final title = item?.title;
      if (title != null) return title.toString();
    } catch (_) {}

    return '';
  }

  String _subtitleOf(dynamic item) {
    try {
      final artist = item?.artist;
      if (artist != null) return artist.name?.toString() ?? '';
    } catch (_) {}

    try {
      final artists = item?.artists;
      if (artists is List && artists.isNotEmpty) {
        return artists.first.name?.toString() ?? '';
      }
    } catch (_) {}

    try {
      return item?.subtitle?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  String _thumbnailOf(dynamic item) {
    try {
      final thumbnails = item?.thumbnails;
      if (thumbnails is List && thumbnails.isNotEmpty) {
        final first = thumbnails.first;
        final url = first?.url?.toString() ?? '';
        if (url.isNotEmpty) return url;
      }
      final url = thumbnails?.url?.toString() ?? '';
      if (url.isNotEmpty) return url;
    } catch (_) {}
    return '';
  }

  String _idOf(dynamic item) {
    try {
      return item?.videoId?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  Color _accentOf(BuildContext context) =>
      Theme.of(context).extension<MusiXAccent>()?.color ??
      ImmersiveTokens.accent;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _voiceSearchService.dispose();
    _debounceTimer?.cancel();
    _suggestionRequestId++;
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}
