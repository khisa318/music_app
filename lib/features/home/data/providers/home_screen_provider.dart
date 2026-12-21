import 'dart:async';

import 'package:collection/collection.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive.dart';
import '../../../../core/models/song_model.dart';
import '../../../../core/providers/connectivity_provider.dart';

part '../../../../generated/home_screen_provider.g.dart';

class HomeScreenProvider with ChangeNotifier {
  HomeScreenProvider({YTMusic? ytMusic})
    : _ytMusicOverride = ytMusic {
    _restoreCachedHomeSections();
  }

  final YTMusic? _ytMusicOverride;
  YTMusic get _ytMusic => _ytMusicOverride ?? GetIt.I<YTMusic>();
  final _collectionEquality = const DeepCollectionEquality();

  bool isHomeSectionsLoading = true;
  String _error = '';
  bool _isOfflineMode = false;
  bool _isLoadingHomeSections = false;
  bool _isRevalidatingHomeSections = false;
  bool _hasInitialized = false;

  List<dynamic> _homeSections = [];

  // Bumped whenever the cached DTO shape changes so stale entries are ignored.
  // V3 stores tracks as SongContentItemDTO; V2 entries were unreadable because
  // the contents list was cast to List<ContentItemDTO> while holding
  // SongInfoDTO values.
  static const String _cacheBoxName = 'home_sections_cache';
  static const String _cacheKey = 'homeSectionsV3';
  static const String _cacheTimestampKey = 'lastFetchTimeV3';

  String get error => _error;
  List<dynamic> get homeSections => _homeSections;
  bool get isOfflineMode => _isOfflineMode;
  bool get _canUseNetwork =>
      _connectivityProvider?.canPerformNetworkOperations() ?? false;

  /// The genuine YouTube Music "Listen again" shelf, surfaced as the Speed Dial.
  ///
  /// YT Music returns this section as a list of `SongDetailed` rather than
  /// albums/playlists, so it is identified by content type instead of by title
  /// (the title is localised and has changed across app versions).
  ///
  /// The feed occasionally mixes a stray album or artist into the shelf, so a
  /// section is accepted as soon as it yields a usable run of tracks rather
  /// than only when every single item parses as a song.
  List<SongInfo> get listenAgainSongs {
    const int minSongsPerShelf = 2;
    const int maxSongs = 12;

    final results = <SongInfo>[];
    final seen = <String>{};

    for (final section in _homeSections) {
      final contents = section.contents;
      if (contents is! List || contents.isEmpty) continue;

      final songs = contents
          .whereType<SongDetailed>()
          .map(_songDetailedToSongInfo)
          .where((song) => seen.add(song.videoId))
          .toList();

      if (songs.length < minSongsPerShelf) continue;

      for (final song in songs) {
        results.add(song);
        if (results.length >= maxSongs) return results;
      }
    }

    return results;
  }

  static SongInfo _songDetailedToSongInfo(SongDetailed song) {
    return SongInfo(
      videoId: song.videoId,
      name: song.name,
      artists: [Artist(name: song.artist.name, id: song.artist.artistId ?? '')],
      thumbnails: song.thumbnails
          .map((t) => Thumbnail(url: t.url, width: t.width, height: t.height))
          .toList(),
      duration: Duration(seconds: song.duration ?? 0),
    );
  }

  /// True when a section is a track shelf, from either the live response
  /// ([SongDetailed]) or the Hive cache (converted back to [SongDetailed]).
  ///
  /// Uses the same rule as [listenAgainSongs] so a shelf is never rendered as
  /// both the Speed Dial and a carousel.
  static bool _isSongShelf(dynamic section) {
    final contents = section.contents;
    if (contents is! List || contents.isEmpty) return false;
    return contents.whereType<SongDetailed>().length >= 2;
  }

  /// Sections that are not song shelves, i.e. the album/playlist carousels.
  /// Song shelves belong to the Speed Dial and would otherwise be duplicated.
  List<dynamic> get carouselSections => _homeSections
      .where(
        (section) =>
            section.contents is List &&
            section.contents.isNotEmpty &&
            !_isSongShelf(section),
      )
      .toList();

  ConnectivityProvider? get _connectivityProvider {
    try {
      return GetIt.I<ConnectivityProvider>();
    } catch (e) {
      return null;
    }
  }

  void _restoreCachedHomeSections() {
    if (!Hive.isBoxOpen(_cacheBoxName)) return;
    try {
      _applyCachedSections(Hive.box<dynamic>(_cacheBoxName).get(_cacheKey));
    } catch (e) {
      debugPrint('Error restoring home sections from cache: $e');
    }
  }

  void _applyCachedSections(dynamic cachedData) {
    if (cachedData is! List) return;
    final sections = cachedData
        .whereType<HomeSectionDTO>()
        .map((dto) => dto.toHomeSection())
        .where((section) => section.contents.isNotEmpty)
        .toList();
    if (sections.isNotEmpty &&
        !_collectionEquality.equals(_homeSections, sections)) {
      _homeSections = sections;
    }
  }

  Future<void> initialize() async {
    try {
      await loadHomeSections();
    } catch (e) {
      _error = 'Failed to initialize YT Music';
      debugPrint(_error);
      isHomeSectionsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadHomeSections({bool forceRefresh = false}) async {
    if (_isLoadingHomeSections || (!forceRefresh && _hasInitialized)) {
      return;
    }
    _isLoadingHomeSections = true;
    var shouldRevalidate = false;

    try {
      if (forceRefresh) {
        isHomeSectionsLoading = _homeSections.isEmpty;
        notifyListeners();
        await _fetchHomeSectionsFromAPI(notify: false);
      } else {
        await loadSavedHomeSections();

        if (_homeSections.isNotEmpty) {
          isHomeSectionsLoading = false;
          _isOfflineMode = !_canUseNetwork;
          if (!_isOfflineMode) _error = '';
          shouldRevalidate = true;
          notifyListeners();
        } else {
          isHomeSectionsLoading = true;
          notifyListeners();
          if (_canUseNetwork) {
            await _fetchHomeSectionsFromAPI(notify: false);
          } else {
            _isOfflineMode = true;
            _error = 'no_cached_data'.tr();
          }
        }
      }
      _hasInitialized = true;
    } finally {
      _isLoadingHomeSections = false;
      isHomeSectionsLoading = false;
      _hasInitialized = _homeSections.isNotEmpty;
      notifyListeners();
    }

    if (shouldRevalidate) {
      unawaited(_revalidateHomeSectionsInBackground());
    }
  }

  Future<void> _revalidateHomeSectionsInBackground() async {
    if (_isRevalidatingHomeSections || !_canUseNetwork) return;
    _isRevalidatingHomeSections = true;
    try {
      await _fetchHomeSectionsFromAPI(notify: false);
    } finally {
      _isRevalidatingHomeSections = false;
      notifyListeners();
    }
  }

  Future<void> refreshData() async {
    await loadHomeSections(forceRefresh: true);
  }

  Future<void> saveHomeSections() async {
    try {
      final dtos = _homeSections
          .map((section) => HomeSectionDTO.fromHomeSection(section))
          .whereType<HomeSectionDTO>()
          .toList();
      if (dtos.isEmpty) return;

      final box = await Hive.openBox<dynamic>(_cacheBoxName);
      await box.put(_cacheKey, dtos);
      await _touchHomeSectionsCacheTimestamp();
    } catch (e) {
      debugPrint('Error saving home sections: $e');
    }
  }

  Future<void> _touchHomeSectionsCacheTimestamp() async {
    try {
      final box = await Hive.openBox<dynamic>(_cacheBoxName);
      await box.put(_cacheTimestampKey, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('Error updating home sections cache timestamp: $e');
    }
  }

  Future<void> loadSavedHomeSections() async {
    try {
      final box = await Hive.openBox<dynamic>(_cacheBoxName);
      _applyCachedSections(box.get(_cacheKey));
      debugPrint('Loaded home sections from cache');
    } catch (e) {
      debugPrint('Error loading home sections: $e');
    }
  }

  Future<void> _fetchHomeSectionsFromAPI({bool notify = true}) async {
    if (!_canUseNetwork) {
      debugPrint('No internet connection - skipping API call');
      _isOfflineMode = true;
      return;
    }

    debugPrint('loading home sections from api');
    if (notify) {
      isHomeSectionsLoading = true;
      notifyListeners();
    }
    try {
      final sections = await _ytMusic.getHomeSections();
      final newSections = sections
          .where(
            (section) =>
                section.contents.isNotEmpty && section.title.isNotEmpty,
          )
          .toList();

      if (!_collectionEquality.equals(_homeSections, newSections)) {
        _homeSections = newSections;
        await saveHomeSections();
      } else {
        await _touchHomeSectionsCacheTimestamp();
      }
      _isOfflineMode = false;
      _error = '';
      debugPrint('Loaded home sections from api');
    } catch (e) {
      debugPrint('Error fetching home sections from API: $e');
      _isOfflineMode = true;
      _error = 'Failed to load data from server';
    } finally {
      if (notify) {
        isHomeSectionsLoading = false;
        notifyListeners();
      }
    }
  }
}

class ContentItem {
  final String name;
  final String contentType;
  final String playlistId;
  final List<Thumbnail> thumbnails;

  ContentItem({
    required this.name,
    required this.contentType,
    required this.playlistId,
    required this.thumbnails,
  });
}

@HiveType(typeId: 3)
class HomeSectionDTO {
  @HiveField(0)
  final String title;
  @HiveField(1)
  final List<dynamic> contents;

  HomeSectionDTO({required this.title, required this.contents});

  /// Converts a live section for the Hive cache.
  ///
  /// The home feed also carries content types that have no DTO here (artists,
  /// videos, …). Those are dropped instead of throwing: a single unconvertible
  /// item used to abort the whole save, which left the cache permanently empty
  /// and forced every launch to re-fetch — or show nothing when offline.
  static HomeSectionDTO? fromHomeSection(HomeSection section) {
    // `whereType<Object>` rather than `whereType<dynamic>`: every element of a
    // List<dynamic> satisfies `is dynamic`, so that would keep the nulls the
    // converter produces for uncacheable content.
    final contents = section.contents
        .map<Object?>(_contentToDto)
        .whereType<Object>()
        .toList();

    if (contents.isEmpty) return null;

    return HomeSectionDTO(title: section.title, contents: contents);
  }

  static dynamic _contentToDto(dynamic content) {
    if (content is AlbumDetailed) {
      return AlbumDetailedDTO.fromAlbumDetailed(content);
    } else if (content is PlaylistDetailed) {
      return PlaylistDetailedDTO.fromPlaylistDetailed(content);
    } else if (content is SongDetailed) {
      return SongContentItemDTO.fromSongDetailed(content);
    }
    return null;
  }

  HomeSection toHomeSection() {
    return HomeSection(
      title: title,
      contents: contents
          .map<Object?>(_dtoToContent)
          .whereType<Object>()
          .toList(),
    );
  }

  static dynamic _dtoToContent(dynamic dto) {
    if (dto is AlbumDetailedDTO) {
      return dto.toAlbumDetailed();
    } else if (dto is PlaylistDetailedDTO) {
      return dto.toPlaylistDetailed();
    } else if (dto is SongContentItemDTO) {
      return dto.toSongDetailed();
    }
    return null;
  }
}

@HiveType(typeId: 8)
class ContentItemDTO {
  @HiveField(0)
  final String name;
  @HiveField(1)
  final String contentType;
  @HiveField(2)
  final String playlistId;
  @HiveField(3)
  final List<ThumbnailFullDTO> thumbnails;

  ContentItemDTO({
    required this.name,
    required this.contentType,
    required this.playlistId,
    required this.thumbnails,
  });
}

@HiveType(typeId: 6)
class AlbumDetailedDTO extends ContentItemDTO {
  @HiveField(4)
  final ArtistBasicDTO artist;
  @HiveField(5)
  final String albumId;

  AlbumDetailedDTO({
    required super.name,
    required super.contentType,
    required super.playlistId,
    required super.thumbnails,
    required this.artist,
    required this.albumId,
  });

  factory AlbumDetailedDTO.fromAlbumDetailed(AlbumDetailed album) {
    return AlbumDetailedDTO(
      name: album.name,
      contentType: album.type,
      playlistId: album.playlistId,
      thumbnails: album.thumbnails
          .map((t) => ThumbnailFullDTO.fromThumbnailFull(t))
          .toList(),
      artist: ArtistBasicDTO.fromArtistBasic(album.artist),
      albumId: album.albumId,
    );
  }

  AlbumDetailed toAlbumDetailed() {
    return AlbumDetailed(
      name: name,
      type: contentType,
      playlistId: playlistId,
      thumbnails: thumbnails.map((t) => t.toThumbnailFull()).toList(),
      artist: artist.toArtistBasic(),
      albumId: albumId,
    );
  }
}

@HiveType(typeId: 7)
class PlaylistDetailedDTO extends ContentItemDTO {
  PlaylistDetailedDTO({
    required super.name,
    required super.contentType,
    required super.playlistId,
    required super.thumbnails,
  });

  factory PlaylistDetailedDTO.fromPlaylistDetailed(PlaylistDetailed playlist) {
    return PlaylistDetailedDTO(
      name: playlist.name,
      contentType: playlist.type,
      playlistId: playlist.playlistId,
      thumbnails: playlist.thumbnails
          .map((t) => ThumbnailFullDTO.fromThumbnailFull(t))
          .toList(),
    );
  }

  PlaylistDetailed toPlaylistDetailed() {
    return PlaylistDetailed(
      name: name,
      type: contentType,
      playlistId: playlistId,
      thumbnails: thumbnails.map((t) => t.toThumbnailFull()).toList(),
      artist: ArtistBasic(name: ''),
    );
  }
}

/// A cached track from a song shelf.
///
/// Extends [ContentItemDTO] deliberately: the generated
/// `HomeSectionDTOAdapter` reads the contents list as
/// `List<ContentItemDTO>`, so every stored item has to be a
/// `ContentItemDTO`. Reusing the trending module's `SongInfoDTO` here
/// violated that and made the reader throw on the first song it met, which
/// silently discarded the entire home cache.
@HiveType(typeId: 9)
class SongContentItemDTO extends ContentItemDTO {
  @HiveField(4)
  final String videoId;
  @HiveField(5)
  final int duration;
  @HiveField(6)
  final String artistName;
  @HiveField(7)
  final String? artistId;

  SongContentItemDTO({
    required super.name,
    required super.contentType,
    required super.playlistId,
    required super.thumbnails,
    required this.videoId,
    required this.duration,
    required this.artistName,
    required this.artistId,
  });

  factory SongContentItemDTO.fromSongDetailed(SongDetailed song) {
    final lastThumbnail = song.thumbnails.isEmpty ? null : song.thumbnails.last;

    return SongContentItemDTO(
      name: song.name,
      contentType: song.type,
      playlistId: song.videoId,
      thumbnails: [
        ThumbnailFullDTO(
          url: lastThumbnail?.url ?? '',
          width: lastThumbnail?.width ?? 0,
          height: lastThumbnail?.height ?? 0,
        ),
      ],
      videoId: song.videoId,
      duration: song.duration ?? 0,
      artistName: song.artist.name,
      artistId: song.artist.artistId,
    );
  }

  SongDetailed toSongDetailed() {
    return SongDetailed(
      type: contentType.isEmpty ? 'SONG' : contentType,
      videoId: videoId,
      name: name,
      artist: ArtistBasic(name: artistName, artistId: artistId),
      duration: duration,
      thumbnails: thumbnails.map((t) => t.toThumbnailFull()).toList(),
    );
  }
}

@HiveType(typeId: 4)
class ArtistBasicDTO {
  @HiveField(0)
  final String name;

  ArtistBasicDTO({required this.name});

  factory ArtistBasicDTO.fromArtistBasic(ArtistBasic artist) {
    return ArtistBasicDTO(name: artist.name);
  }

  ArtistBasic toArtistBasic() {
    return ArtistBasic(name: name);
  }
}

@HiveType(typeId: 5)
class ThumbnailFullDTO {
  @HiveField(0)
  final String url;
  @HiveField(1)
  final int width;
  @HiveField(2)
  final int height;

  ThumbnailFullDTO({
    required this.url,
    required this.width,
    required this.height,
  });

  factory ThumbnailFullDTO.fromThumbnailFull(ThumbnailFull thumbnail) {
    return ThumbnailFullDTO(
      url: thumbnail.url,
      width: thumbnail.width,
      height: thumbnail.height,
    );
  }

  ThumbnailFull toThumbnailFull() {
    return ThumbnailFull(url: url, width: width, height: height);
  }
}
