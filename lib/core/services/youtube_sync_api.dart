class YouTubePlaylistImport {
  const YouTubePlaylistImport({
    required this.id,
    required this.title,
    required this.thumbnail,
    required this.songs,
    this.etag = '',
  });

  final String id;
  final String title;
  final String thumbnail;
  final List<Map<String, dynamic>> songs;
  final String etag;
}

class YouTubeDataApiException implements Exception {
  const YouTubeDataApiException(this.message, {this.requiresReconnect = false});

  final String message;
  final bool requiresReconnect;

  @override
  String toString() => message;
}

abstract class YouTubeSyncApi {
  Future<List<YouTubePlaylistImport>> fetchMyPlaylists(String? token);

  Future<String> createPlaylist({
    String? token,
    required String title,
    String description = '',
    String privacyStatus = 'private',
  });

  Future<void> updatePlaylist({
    String? token,
    required String playlistId,
    required String title,
    String? description,
  });

  Future<void> deletePlaylist({String? token, required String playlistId});

  Future<String> addPlaylistItem({
    String? token,
    required String playlistId,
    required String videoId,
  });

  Future<void> deletePlaylistItem({
    String? token,
    required String playlistId,
    required String playlistItemId,
  });

  Future<void> movePlaylistItem({
    String? token,
    required String playlistItemId,
    required String playlistId,
    required String videoId,
    required int position,
    List<String>? orderedRemoteItemIds,
  });

  Future<void> movePlaylistItems({
    String? token,
    required String playlistId,
    required List<String> orderedRemoteItemIds,
  });

  void close();
}
