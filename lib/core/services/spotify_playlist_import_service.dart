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
  const SpotifyPlaylistImportService();

  static const int _foregroundImportCount = 10;

  Future<SpotifyPlaylistImportResult> importPlaylist(
    SpotifyPlaylist playlist,
    PlaylistAlbumLibraryProvider provider, {
    void Function(int completed, int total)? onProgress,
  }) async {
    final tracks = playlist.tracks;
    final totalTracks = tracks.length;
    final playlistName = await provider.createPlaylistWithUniqueName(
      playlist.name,
      thumbnail: playlist.thumbnail,
    );
    final foregroundTracks = tracks.take(_foregroundImportCount).toList();
    final remainingTracks = tracks.skip(_foregroundImportCount).toList();
    final foregroundSongs = await SpotifyTrackMatcher().matchAll(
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
