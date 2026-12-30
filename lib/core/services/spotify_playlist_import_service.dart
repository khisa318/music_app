import 'package:flutter/foundation.dart';

import '../../features/playlists/data/providers/playlist_album_library_provider.dart';
import 'spotify_playlist_service.dart';
import 'spotify_track_matcher.dart';

class SpotifyPlaylistImportResult {
  const SpotifyPlaylistImportResult({
    required this.playlistName,
    required this.matchedTracks,
    required this.totalTracks,
    required this.emptyMatch,
    required this.hasBackgroundMatching,
  });

  final String playlistName;
  final int matchedTracks;
  final int totalTracks;
  final bool emptyMatch;
  final bool hasBackgroundMatching;

  bool get partiallyMatched =>
      !hasBackgroundMatching && matchedTracks < totalTracks;
}

class SpotifyPlaylistImportService {
  static const int _foregroundImportCount = 10;

  const SpotifyPlaylistImportService({
    this.matcher,
    this.foregroundCount = _foregroundImportCount,
  });

  final SpotifyTrackMatcherApi? matcher;
  final int foregroundCount;

  Future<SpotifyPlaylistImportResult> importPlaylist(
    SpotifyPlaylist playlist,
    PlaylistAlbumLibraryProvider provider, {
    void Function(int completed, int total)? onProgress,
    int? foregroundCount,
    SpotifyTrackMatcherApi? matcher,
  }) async {
    final trackMatcher = matcher ?? this.matcher ?? SpotifyTrackMatcher();
    final foregroundLimit = foregroundCount ?? this.foregroundCount;
    final tracks = playlist.tracks;
    final totalTracks = tracks.length;
    final playlistName = await provider.createPlaylistWithUniqueName(
      playlist.name,
      thumbnail: playlist.thumbnail,
      spotifyPlaylistId: playlist.id,
    );
    final foregroundTracks = tracks.take(foregroundLimit).toList();
    final remainingTracks = tracks.skip(foregroundLimit).toList();
    final foregroundSongs = await trackMatcher.matchAll(
      foregroundTracks,
      onProgress: (completed, _) => onProgress?.call(completed, totalTracks),
    );

    for (final song in foregroundSongs) {
      await provider.saveSongToPlaylist(playlistName, song);
    }

    if (foregroundSongs.isEmpty && remainingTracks.isEmpty) {
      await provider.deleteCreatedPlaylist(playlistName);
      return SpotifyPlaylistImportResult(
        playlistName: playlistName,
        matchedTracks: 0,
        totalTracks: totalTracks,
        emptyMatch: true,
        hasBackgroundMatching: false,
      );
    }

    if (remainingTracks.isNotEmpty) {
      provider.importSpotifyTracksIntoPlaylist(
        playlistName,
        remainingTracks,
        totalTracks: totalTracks,
        alreadyMatched: foregroundSongs.length,
        matcher: trackMatcher,
      );
    }

    debugPrint(
      'Imported ${foregroundSongs.length} Spotify tracks into $playlistName; '
      '${remainingTracks.length} continue matching in the background.',
    );
    return SpotifyPlaylistImportResult(
      playlistName: playlistName,
      matchedTracks: foregroundSongs.length,
      totalTracks: totalTracks,
      emptyMatch: false,
      hasBackgroundMatching: remainingTracks.isNotEmpty,
    );
  }
}
