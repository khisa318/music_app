import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:get_it/get_it.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../features/equalizer/presentation/data/services/equalizer_services.dart';
import '../../shared/components/app_snackbar.dart';
import '../models/song_model.dart';
import '../providers/download_provider.dart';
import '../providers/player_provider.dart';
import '../providers/queued_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/stats_provider.dart';
import '../utils/palette_generator.dart';
import 'audio_url_isolate.dart';
import 'audio_url_service.dart';
import 'media_kit_player_adapter.dart';
import 'queue_storage_service.dart';
import 'settings_storage_service.dart';
import 'temp_audio_cache_service.dart';

class CanceledException implements Exception {
  final String message;

  CanceledException([this.message = 'Operation cancelled']);

  @override
  String toString() => 'CanceledException: $message';
}

enum ProcessingState { idle, loading, buffering, ready, completed }

class PlayerState {
  final bool playing;
  final ProcessingState processingState;

  const PlayerState(this.playing, this.processingState);
}

class PlayerService {
  final MediaKitPlayerAdapter _mediaKitAdapter;
  final AudioUrlService _audioUrlService;

  final TempAudioCacheService _tempAudioCacheService = TempAudioCacheService();

  final PlayerProvider playerProvider;
  final QueueProvider queueProvider;
  final DownloadProvider downloadProvider;
  final StatsProvider statsProvider;

  final YoutubeExplode _yt = GetIt.I<YoutubeExplode>();

  final ValueNotifier<Color> backgroundColorNotifier = ValueNotifier<Color>(
    Colors.black,
  );
  final ValueNotifier<List<Color>> backgroundPaletteNotifier =
      ValueNotifier<List<Color>>(ColorPaletteService.defaultPalette);

  final ValueNotifier<bool> isFetchingStreamUrlNotifier = ValueNotifier<bool>(
    false,
  );

  Timer? _bufferingTimeoutTimer;

  Timer? sleepTimer;
  DateTime? sleepTimerEnd;

  final ValueNotifier<Duration?> sleepTimerRemaining = ValueNotifier<Duration?>(
    null,
  );

  bool get isSleepTimerActive => sleepTimerEnd != null;

  bool isExplicitlySettingSong = false;

  /// Tracks re-entrant [playSong] calls (the unavailable-song skip chain) so
  /// the "restore previous song" cleanup only runs at the outermost level.
  int _playSongNesting = 0;

  /// Incremented whenever playback moves to a freshly chosen song. Async
  /// failure/retry chains capture the generation they started with and stop
  /// once it changes, so a stale chain cannot skip past or overwrite a song
  /// the user picked in the meantime.
  int _playGeneration = 0;

  int _beginPlaybackTransition() {
    _playGeneration++;
    _bufferingTimeoutTimer?.cancel();
    _bufferingTimeoutTimer = null;
    return _playGeneration;
  }

  final StreamController<PlayerState> _playerStateController =
      StreamController<PlayerState>.broadcast();

  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();

  final StreamController<Duration?> _durationController =
      StreamController<Duration?>.broadcast();

  final StreamController<Duration> _bufferedController =
      StreamController<Duration>.broadcast();

  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();

  Stream<PlayerState> get playerStateStream async* {
    yield PlayerState(_isPlaying, _processingState);
    yield* _playerStateController.stream;
  }

  Stream<Duration> get positionStream async* {
    yield _position;
    yield* _positionController.stream;
  }

  Stream<Duration?> get durationStream async* {
    yield _duration;
    yield* _durationController.stream;
  }

  Stream<Duration> get bufferedPositionStream async* {
    yield _mediaKitAdapter.currentBuffered;
    yield* _bufferedController.stream;
  }

  Stream<bool> get playingStream async* {
    yield _isPlaying;
    yield* _playingController.stream;
  }

  bool _isPlaying = false;

  bool _disposed = false;

  Duration _position = Duration.zero;

  Duration? _duration;

  Duration _bufferedPosition = Duration.zero;

  double _playbackSpeed = 1.0;

  double _volume = 1.0;

  ProcessingState _processingState = ProcessingState.idle;

  bool _wasPlayingBeforeInterruption = false;

  bool _audioInterruptionActive = false;

  bool _handlingInterruption = false;

  bool _resumeAfterInterruptionScheduled = false;

  bool _isHandlingCompletion = false;

  static const int _prebufferThresholdSeconds = 15;

  // IMPORTANT:
  // A song gets exactly 2 playback attempts before we skip it.
  static const int _maxSongPlaybackAttempts = 2;

  bool _prebufferStarted = false;

  SongInfo? _prebufferedSong;

  /// Identifier of the track media_kit currently has loaded, or null when
  /// nothing valid is loaded. Used to keep the actually-playing audio in sync
  /// with [PlayerProvider.currentSong] (the title shown in the UI) so we never
  /// resume a stale track after a playback failure.
  String? _loadedSongId;

  AudioSession? _audioSession;

  Timer? _positionSaveTimer;

  static const Duration _positionSaveInterval = Duration(seconds: 10);

  StreamSubscription<bool>? _playingSubscription;

  StreamSubscription<Duration>? _positionSubscription;

  StreamSubscription<Duration?>? _durationSubscription;

  StreamSubscription<Duration>? _bufferSubscription;

  StreamSubscription<bool>? _completedSubscription;

  StreamSubscription<bool>? _bufferingSubscription;

  StreamSubscription<AudioInterruptionEvent>? _interruptionSubscription;

  StreamSubscription<void>? _becomingNoisySubscription;

  String? _currentStatsSongId;
  String? _currentStatsSongTitle;
  String? _currentStatsSongArtist;
  int? _currentStatsSessionStartPosition;

  RepeatMode _loopMode = RepeatMode.off;

  MediaKitPlayerAdapter get mediaKitAdapter => _mediaKitAdapter;

  dynamic get audioPlayerInstance => null;

  YoutubeExplode get yt => _yt;

  double get volume => _volume;

  bool get isPlaying => _isPlaying;

  PlayerState get playerStateSnapshot =>
      PlayerState(_isPlaying, _processingState);

  PlayerService(
    this.playerProvider,
    this.queueProvider,
    this.downloadProvider,
    this.statsProvider,
  ) : _mediaKitAdapter = MediaKitPlayerAdapter(),
      _audioUrlService = AudioUrlService(downloadProvider) {
    _bindMediaKitStreams();

    _setupCompletionHandling();

    _restoreSleepTimerIfNeeded();

    _initializeAudioSession();

    _restoreSavedVolume();

    unawaited(_tempAudioCacheService.cleanupExpiredCache());

    if (!GetIt.I.isRegistered<EqualizerService>()) {
      GetIt.I.registerSingleton<EqualizerService>(EqualizerService());
    }

    unawaited(() async {
      await GetIt.I<EqualizerService>().bindPlayer(_mediaKitAdapter);
    }());
  }

  // ===========================================================================
  // MEDIA KIT STREAMS
  // ===========================================================================

  void _bindMediaKitStreams() {
    _playingSubscription = _mediaKitAdapter.playingStream.listen((playing) {
      _isPlaying = playing;

      if (playing && _processingState == ProcessingState.loading) {
        _processingState = ProcessingState.ready;
      }

      _emitState();

      _setupStatsOnPlayStateChange();
    });

    _positionSubscription = _mediaKitAdapter.positionStream.listen((position) {
      _position = position;
      _positionController.add(position);
      _checkAndTriggerPrebuffer(position, _duration);
    });

    _durationSubscription = _mediaKitAdapter.durationStream.listen((duration) {
      _duration = duration;
      _durationController.add(duration);
    });

    _bufferSubscription = _mediaKitAdapter.bufferedPositionStream.listen((
      buffered,
    ) {
      if (buffered != _bufferedPosition) {
        _bufferedPosition = buffered;
        _bufferedController.add(buffered);
      }
    });

    _completedSubscription = _mediaKitAdapter.completedStream.listen((done) {
      if (!done) return;

      _processingState = ProcessingState.completed;

      _emitState();

      _handlePlaybackCompletion();
    });

    _bufferingSubscription = _mediaKitAdapter.bufferingStream.listen((
      buffering,
    ) {
      if (buffering) {
        if (_processingState != ProcessingState.loading) {
          _processingState = ProcessingState.buffering;
          _emitState();
        }

        _bufferingTimeoutTimer?.cancel();

        _bufferingTimeoutTimer = Timer(
          const Duration(seconds: 15),
          _handleBufferingTimeout,
        );
      } else {
        _bufferingTimeoutTimer?.cancel();

        if (_processingState == ProcessingState.buffering) {
          _processingState = ProcessingState.ready;
          _emitState();
        }
      }
    });
  }

  void _setupCompletionHandling() {}

  // ===========================================================================
  // BUFFERING
  // ===========================================================================

  Future<void> _handleBufferingTimeout() async {
    final generation = _playGeneration;

    if (_processingState != ProcessingState.buffering) {
      return;
    }

    final currentSong = playerProvider.currentSong;

    if (currentSong == null || playerProvider.currentLocalSong != null) {
      return;
    }

    final wasPlaying =
        _isPlaying || _processingState == ProcessingState.buffering;
    final currentPos = _position;

    debugPrint(
      'Buffering timeout, retrying to fetch stream for '
      '${currentSong.name}',
    );

    try {
      await _openSong(
        currentSong,
        playWhenReady: false,
        forceRefresh: true,
        generation: generation,
      );

      if (generation != _playGeneration) return;

      await Future.delayed(const Duration(milliseconds: 300));

      if (generation != _playGeneration) return;

      if (currentPos > Duration.zero) {
        await seek(currentPos);

        if (generation != _playGeneration) return;
      }

      if (wasPlaying) {
        await play();
      }
    } catch (e) {
      debugPrint('Buffering retry failed: $e');
    }
  }

  // ===========================================================================
  // STATE
  // ===========================================================================

  void _emitState() {
    final state = PlayerState(_isPlaying, _processingState);

    _playerStateController.add(state);

    _playingController.add(_isPlaying);
  }

  // ===========================================================================
  // VOLUME
  // ===========================================================================

  Future<void> _restoreSavedVolume() async {
    final box = await SettingsStorageService.getBox();

    _volume = ((box.get('volumeLevel') as num?)?.toDouble() ?? 1.0).clamp(
      0.0,
      1.5,
    );

    await _mediaKitAdapter.setVolume(_volume);
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.5);

    await _mediaKitAdapter.setVolume(_volume);

    final box = await SettingsStorageService.getBox();

    await box.put('volumeLevel', _volume);
  }

  // ===========================================================================
  // POSITION / SPEED
  // ===========================================================================

  Future<Duration> getCurrentPosition() async {
    return _position;
  }

  double getPlaybackSpeed() {
    return _playbackSpeed;
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed;

    await _mediaKitAdapter.setSpeed(speed);
  }

  Future<void> seek(Duration position) async {
    await _mediaKitAdapter.seek(position);

    _position = position;

    _positionController.add(position);
  }

  // ===========================================================================
  // PLAYBACK POSITION PERSISTENCE
  // ===========================================================================

  void _startPositionSaveTimer() {
    _positionSaveTimer ??= Timer.periodic(_positionSaveInterval, (_) {
      if (!_isPlaying) return;

      unawaited(_persistCurrentPosition());
    });
  }

  Future<void> _persistCurrentPosition() async {
    final song = playerProvider.currentSong;

    if (song == null || playerProvider.currentLocalSong != null) return;

    // Podcast progress is owned by PodcastProvider (per-episode), not the
    // single-slot music resume position.
    if (song.isPodcast) return;

    if (_position <= Duration.zero) return;

    await QueueStorage.savePosition(song.videoId, _position.inMilliseconds);
  }

  Future<void> _stopPositionSaveTimer() async {
    _positionSaveTimer?.cancel();

    _positionSaveTimer = null;

    await _persistCurrentPosition();
  }

  // ===========================================================================
  // PLAY / PAUSE / STOP
  // ===========================================================================

  Future<void> play() async {
    debugPrint('[PlayerService] play() requested');

    await _setAudioSessionActive(true);

    final currentSong = playerProvider.currentSong;
    final hasLocalSong = playerProvider.currentLocalSong != null;

    if (!hasLocalSong) {
      // Nothing valid is loaded (e.g. the previous song failed and was
      // cleared). Resuming media_kit here would play whatever stale track it
      // still holds while the UI shows a different title. Do nothing instead.
      if (currentSong == null) {
        debugPrint('[PlayerService] play() ignored: no current song');
        return;
      }

      // The UI's current song is not the track media_kit actually has loaded
      // (stale source after a failure). Re-resolve it so the title and the
      // audio stay in sync instead of blindly resuming the wrong track.
      if (_loadedSongId != currentSong.videoId) {
        debugPrint(
          '[PlayerService] play() re-resolving mismatched track '
          '${currentSong.name}',
        );
        await playSong(currentSong);
        return;
      }
    }

    await _mediaKitAdapter.play();

    _processingState = ProcessingState.ready;

    _startPositionSaveTimer();

    _emitState();
  }

  Future<void> pause() async {
    debugPrint('[PlayerService] pause() requested');

    unawaited(_recordCurrentPlaybackEnd());

    await _mediaKitAdapter.pause();

    if (!_audioInterruptionActive) {
      await _setAudioSessionActive(false);
    }

    _processingState = ProcessingState.ready;

    await _stopPositionSaveTimer();

    _emitState();
  }

  Future<void> stop() async {
    debugPrint('[PlayerService] stop() requested');

    await _recordCurrentPlaybackEnd();

    await _stopPositionSaveTimer();

    await _mediaKitAdapter.stop();

    await _setAudioSessionActive(false);

    _audioInterruptionActive = false;

    _wasPlayingBeforeInterruption = false;

    _processingState = ProcessingState.idle;

    _loadedSongId = null;

    _position = Duration.zero;

    _emitState();
  }

  // ===========================================================================
  // SONG LOADING
  // ===========================================================================

  Future<void> loadSong(SongInfo song) async {
    try {
      await _openSong(song, playWhenReady: false);

      updateBackgroundColor(
        song.thumbnails.isNotEmpty ? song.thumbnails.first.url : null,
      );
    } catch (e, stack) {
      debugPrint('Error loading song: $e');
      debugPrint('$stack');
    }
  }

  DateTime? _lastStreamErrorShownAt;

  /// Surfaces playback failures the user can act on.
  ///
  /// YouTube's bot check is transient and worth telling the user about;
  /// everything else is handled by the normal "skip to next" flow. Throttled
  /// so the retry attempts around a single song do not stack snackbars.
  void _handleStreamFetchError(String errorType, String message) {
    if (errorType != 'bot_check') return;

    final now = DateTime.now();

    if (_lastStreamErrorShownAt != null &&
        now.difference(_lastStreamErrorShownAt!) <
            const Duration(seconds: 15)) {
      return;
    }

    _lastStreamErrorShownAt = now;

    final context = GetIt.I<SettingsProvider>().navigatorKey.currentContext;

    if (context == null || !context.mounted) return;

    AppSnackBar.showWarning(context, message);
  }

  bool _isCurrentPlayback(int? generation) =>
      generation == null || generation == _playGeneration;

  void _ensureCurrentPlayback(int? generation) {
    if (!_isCurrentPlayback(generation)) {
      throw CanceledException('A newer playback selection was made');
    }
  }

  Future<void> _openSong(
    SongInfo song, {
    required bool playWhenReady,
    bool forceRefresh = false,
    int? generation,
    void Function(String errorType, String message)? onStreamError,
  }) async {
    _ensureCurrentPlayback(generation);
    _prebufferStarted = false;
    _prebufferedSong = null;

    isFetchingStreamUrlNotifier.value = true;

    _processingState = ProcessingState.loading;

    _emitState();

    if (playWhenReady) {
      await _setAudioSessionActive(true);
      _ensureCurrentPlayback(generation);

      // A fresh manual (or auto-next) start begins at position 0, so any
      // previously saved position for this song is stale.
      await QueueStorage.clearPosition();
      _ensureCurrentPlayback(generation);
    }

    try {
      final settingsProvider = GetIt.I<SettingsProvider>();

      final isTempCacheEnabled =
          settingsProvider.audioCacheEnabled && !song.isPodcast;

      final directUrl = song.audioUrl?.trim();

      if (directUrl != null && directUrl.isNotEmpty) {
        // Podcasts already carry a playable RSS enclosure URL, so skip the
        // YouTube/JioSaavn resolver and open the stream directly.
        await _mediaKitAdapter.openUri(directUrl, play: playWhenReady);
        _ensureCurrentPlayback(generation);
      } else {
        final downloadedPath = await downloadProvider.getDownloadedSongPath(
          song.videoId,
        );
        _ensureCurrentPlayback(generation);

        if (downloadedPath != null) {
          await _mediaKitAdapter.openPath(downloadedPath, play: playWhenReady);
          _ensureCurrentPlayback(generation);
        } else {
          final cachedFile = isTempCacheEnabled
              ? await _tempAudioCacheService.getCachedFile(song)
              : null;
          _ensureCurrentPlayback(generation);

          if (cachedFile != null) {
            await _mediaKitAdapter.openPath(
              cachedFile.path,
              play: playWhenReady,
            );
            _ensureCurrentPlayback(generation);
          } else {
            final audioData = await _audioUrlService.getAudioUrl(
              song,
              forceRefresh: forceRefresh,
              onError: onStreamError ?? _handleStreamFetchError,
            );
            _ensureCurrentPlayback(generation);

            final audioUrl = audioData?['url'] as String?;

            if (audioUrl == null) {
              throw Exception('Failed to get audio URL');
            }

            await _mediaKitAdapter.openUri(audioUrl, play: playWhenReady);
            _ensureCurrentPlayback(generation);

            if (isTempCacheEnabled) {
              unawaited(() async {
                try {
                  await _tempAudioCacheService.downloadAndCacheFile(
                    audioUrl,
                    song,
                  );
                } catch (e) {
                  debugPrint('Failed to cache song in background: $e');
                }
              }());
            }
          }
        }
      }

      _ensureCurrentPlayback(generation);
      if (GetIt.I.isRegistered<EqualizerService>()) {
        unawaited(GetIt.I<EqualizerService>().applyToBoundPlayer());
      }

      // media_kit now holds this track, so it is safe to resume/seek it later.
      _loadedSongId = song.videoId;

      _duration = song.duration;

      _durationController.add(_duration);

      _processingState = ProcessingState.ready;

      _emitState();
    } catch (e) {
      // The open did not complete, so media_kit must not be treated as holding
      // a valid track (it may still hold the previous song or a broken one).
      if (_isCurrentPlayback(generation)) {
        _loadedSongId = null;
        _processingState = ProcessingState.idle;
        _emitState();
      }

      rethrow;
    } finally {
      if (_isCurrentPlayback(generation)) {
        isFetchingStreamUrlNotifier.value = false;
      }
    }
  }

  // ===========================================================================
  // PLAY SONG
  // ===========================================================================

  Future<bool> playSong(
    SongInfo song, {
    int maxRetries = _maxSongPlaybackAttempts,
    bool skipToNextOnFailure = true,
    int? generation,
  }) async {
    // A skip chain passes its own generation so it stays one logical
    // transition; every fresh selection (including next/previous) gets a new
    // generation and invalidates any chain still in flight.
    final int activeGeneration = generation ?? _beginPlaybackTransition();

    if (activeGeneration != _playGeneration) return false;

    final isTopLevelPlay = _playSongNesting == 0;
    _playSongNesting++;

    // Snapshot of whatever was current before this attempt. If the new song
    // cannot be opened and nothing else takes over, the player must fall back
    // to this - otherwise the UI keeps showing the failed song's title while
    // the old audio (or silence) is what the user actually gets.
    final SongInfo? previousSong = playerProvider.currentSong;
    final Map<String, dynamic>? previousLocalSong =
        playerProvider.currentLocalSong;

    try {
      isExplicitlySettingSong = true;

      _audioInterruptionActive = false;

      _wasPlayingBeforeInterruption = false;

      if (_isPlaying) {
        await _mediaKitAdapter.pause();

        if (activeGeneration != _playGeneration) return false;

        _isPlaying = false;

        _emitState();
      }

      if (activeGeneration != _playGeneration) return false;

      playerProvider.setCurrentSong(song);

      unawaited(_recordCurrentPlaybackEnd());

      final attempts = maxRetries < 1 ? 1 : maxRetries;
      var botCheckEncountered = false;

      for (int attempt = 1; attempt <= attempts; attempt++) {
        if (activeGeneration != _playGeneration) return false;

        try {
          debugPrint(
            '▶ Playing ${song.name} '
            '(attempt $attempt/$attempts)',
          );

          await _openSong(
            song,
            playWhenReady: true,
            forceRefresh: attempt > 1,
            generation: activeGeneration,
            onStreamError: (errorType, message) {
              if (errorType == 'bot_check') botCheckEncountered = true;
              _handleStreamFetchError(errorType, message);
            },
          );

          if (activeGeneration != _playGeneration) return false;

          if (!song.isPodcast) {
            _currentStatsSongId = song.videoId;

            _currentStatsSongTitle = song.name;

            _currentStatsSongArtist = song.artists
                .map((a) => a.name)
                .join(', ');

            _currentStatsSessionStartPosition =
                (await getCurrentPosition()).inSeconds;

            if (activeGeneration != _playGeneration) return false;

            statsProvider.recordPlayStart(
              _currentStatsSongId!,
              _currentStatsSongTitle!,
              _currentStatsSongArtist!,
              _currentStatsSessionStartPosition!,
            );
          } else {
            _currentStatsSongId = null;
            _currentStatsSongTitle = null;
            _currentStatsSongArtist = null;
            _currentStatsSessionStartPosition = null;
          }

          isExplicitlySettingSong = false;

          debugPrint('✓ Successfully started ${song.name}');

          final nextSong = queueProvider.peekNext();
          if (nextSong != null) {
            unawaited(_prefetchNextStream(nextSong, activeGeneration));
          }

          return true;
        } catch (e) {
          debugPrint(
            '⚠ playSong attempt '
            '$attempt/$attempts failed for '
            '${song.name}: $e',
          );

          if (botCheckEncountered) break;

          if (attempt < attempts) {
            await Future.delayed(const Duration(milliseconds: 300));
          }

          if (activeGeneration != _playGeneration) return false;
        }
      }

      // -------------------------------------------------------------------------
      // BOTH ATTEMPTS FAILED
      // -------------------------------------------------------------------------

      debugPrint(
        '⚠ Song unavailable after $attempts attempts: '
        '${song.name}',
      );

      isExplicitlySettingSong = false;

      if (activeGeneration != _playGeneration) return false;

      final movedToAnotherSong = await _handleUnavailableSong(
        song,
        skipToNext: skipToNextOnFailure && !botCheckEncountered,
        generation: activeGeneration,
      );

      if (activeGeneration != _playGeneration) return false;

      // The whole chain failed: no song in the queue could be opened. Only
      // the outermost call restores state, so intermediate retries in the
      // chain do not fight over the previous-song snapshot.
      if (!movedToAnotherSong && isTopLevelPlay) {
        await _restorePreviousPlaybackState(previousSong, previousLocalSong);
      }

      return false;
    } finally {
      _playSongNesting--;
    }
  }

  // ===========================================================================
  // UNAVAILABLE SONG
  // ===========================================================================

  /// Returns true when a different song was successfully started as a
  /// replacement, false when nothing could be played.
  Future<bool> _handleUnavailableSong(
    SongInfo song, {
    bool skipToNext = true,
    required int generation,
  }) async {
    if (generation != _playGeneration) return false;

    debugPrint('⚠ Current song is not available: ${song.name}');

    _processingState = ProcessingState.idle;

    _isPlaying = false;

    _emitState();

    // The current song failed and nothing will play it: clear it so the UI
    // title does not stay stuck on a dead/failed song. If there is a next
    // song, playSong() below re-sets _currentSong to it.
    playerProvider.clearCurrentSong();

    // media_kit still holds the previously playing track. Stop it and forget
    // the loaded id so a later play() cannot resume that stale audio while the
    // UI shows a different (or no) title.
    try {
      await _mediaKitAdapter.stop();
    } catch (e) {
      debugPrint('Failed to stop stale media after failure: $e');
    }

    if (generation != _playGeneration) return false;

    _loadedSongId = null;

    // -------------------------------------------------------------------------
    // IMPORTANT:
    //
    // Do NOT recursively call playSong() on the same song.
    // Remove/advance the queue position first, then play the next item.
    // -------------------------------------------------------------------------

    if (!skipToNext) {
      return false;
    }

    final nextSong = queueProvider.getNextSong();

    if (nextSong == null) {
      debugPrint('⚠ No next song available after unavailable song.');

      return false;
    }

    if (nextSong.videoId == song.videoId) {
      // Only one song in the queue - skipping would just retry the same
      // broken stream forever.
      debugPrint('⚠ Next song is the same as the failed song; stopping.');

      return false;
    }

    debugPrint(
      '▶ Skipping unavailable song and moving to: '
      '${nextSong.name}',
    );

    final success = await playSong(
      nextSong,
      maxRetries: _maxSongPlaybackAttempts,
      skipToNextOnFailure: true,
      generation: generation,
    );

    if (generation != _playGeneration) return false;

    if (!success) {
      debugPrint('⚠ Next song also failed: ${nextSong.name}');
    }

    return success;
  }

  /// Puts the player back into a consistent state after a failed play
  /// attempt: audio stopped, and the provider showing whichever song was
  /// current before the attempt (or nothing, if there was none).
  Future<void> _restorePreviousPlaybackState(
    SongInfo? previousSong,
    Map<String, dynamic>? previousLocalSong,
  ) async {
    debugPrint(
      '↩ Restoring previous playback state after failed play '
      '(previous: ${previousSong?.name ?? previousLocalSong?['title'] ?? 'none'})',
    );

    try {
      await _mediaKitAdapter.stop();
    } catch (e) {
      debugPrint('Failed to stop player while restoring state: $e');
    }

    _isPlaying = false;
    _processingState = ProcessingState.idle;
    _position = Duration.zero;
    _duration = null;

    _emitState();

    if (previousLocalSong != null) {
      playerProvider.updateCurrentLocalSong(previousLocalSong);
    } else if (previousSong != null) {
      await playerProvider.setCurrentSong(previousSong);
    } else {
      playerProvider.clearCurrentSong();
    }
  }

  // ===========================================================================
  // LOCAL AUDIO
  // ===========================================================================

  Future<void> playLocalAudioWithQueue(
    String filePath,
    Map<String, dynamic> songData,
    List<Map<String, dynamic>> songQueue,
    int currentIndex,
  ) async {
    final generation = _beginPlaybackTransition();

    isExplicitlySettingSong = true;

    _audioInterruptionActive = false;

    _wasPlayingBeforeInterruption = false;

    await _recordCurrentPlaybackEnd();

    if (generation != _playGeneration) return;

    await stop();

    if (generation != _playGeneration) return;

    await playerProvider.setCurrentLocalSongWithQueue(
      songData,
      songQueue,
      currentIndex,
    );

    if (generation != _playGeneration) return;

    await _setAudioSessionActive(true);

    if (generation != _playGeneration) return;

    await _mediaKitAdapter.openPath(filePath, play: true);

    if (generation != _playGeneration) return;

    _loadedSongId = songData['id']?.toString();

    _processingState = ProcessingState.ready;

    _emitState();

    updateBackgroundColor(songData['thumbnail']?.toString());

    isExplicitlySettingSong = false;
  }

  // ===========================================================================
  // NEXT
  // ===========================================================================

  Future<void> playNext({int retryCount = 0}) async {
    if (playerProvider.currentLocalSong != null) {
      final nextSong = queueProvider.getNextSong();

      if (nextSong == null) {
        await seek(Duration.zero);
        await pause();
        return;
      }

      final nextIndex = queueProvider.currentIndex;

      final localSongs =
          playerProvider.currentLocalSong!['queue']
              as List<Map<String, dynamic>>?;

      if (localSongs != null &&
          nextIndex >= 0 &&
          nextIndex < localSongs.length) {
        final nextLocalSong = localSongs[nextIndex];

        final localPath = nextLocalSong['localPath']?.toString();

        if (localPath != null && localPath.isNotEmpty) {
          await playLocalAudioWithQueue(
            localPath,
            nextLocalSong,
            localSongs,
            nextIndex,
          );
        }
      }

      return;
    }

    final queuedNext = queueProvider.peekNext();
    if (queuedNext != null &&
        _prebufferedSong?.videoId == queuedNext.videoId &&
        _mediaKitAdapter.isNextTrackReady &&
        await _playPrebufferedNext(queuedNext)) {
      return;
    }

    final nextSong = queueProvider.getNextSong();

    if (nextSong != null) {
      final success = await playSong(
        nextSong,
        maxRetries: _maxSongPlaybackAttempts,
        skipToNextOnFailure: true,
      );

      if (!success) {
        debugPrint('⚠ playNext: song could not be played.');
      }
    }
  }

  Future<bool> _playPrebufferedNext(SongInfo song) async {
    final generation = _beginPlaybackTransition();
    await _recordCurrentPlaybackEnd();
    if (generation != _playGeneration ||
        queueProvider.peekNext()?.videoId != song.videoId) {
      return false;
    }

    isExplicitlySettingSong = true;
    try {
      final swapped = await _mediaKitAdapter.swapToPrebuffered();
      if (!swapped || generation != _playGeneration) return false;
    } catch (error) {
      debugPrint('[Prebuffer] Manual next swap failed: $error');
      return false;
    } finally {
      isExplicitlySettingSong = false;
    }

    queueProvider.getNextSong();
    playerProvider.setCurrentSong(song);
    _loadedSongId = song.videoId;
    _isPlaying = true;
    _processingState = ProcessingState.ready;
    _duration = song.duration;
    _durationController.add(_duration);
    _emitState();

    if (GetIt.I.isRegistered<EqualizerService>()) {
      unawaited(GetIt.I<EqualizerService>().bindPlayer(_mediaKitAdapter));
    }

    if (!song.isPodcast) {
      _currentStatsSongId = song.videoId;
      _currentStatsSongTitle = song.name;
      _currentStatsSongArtist = song.artists.map((a) => a.name).join(', ');
      _currentStatsSessionStartPosition = 0;
      statsProvider.recordPlayStart(
        _currentStatsSongId!,
        _currentStatsSongTitle!,
        _currentStatsSongArtist!,
        0,
      );
    }

    updateBackgroundColor(
      song.thumbnails.isNotEmpty ? song.thumbnails.first.url : null,
    );
    _prebufferStarted = false;
    _prebufferedSong = null;
    try {
      await QueueStorage.clearPosition();
    } catch (error) {
      debugPrint('[Prebuffer] Could not clear previous song position: $error');
    }
    return true;
  }

  // ===========================================================================
  // PREVIOUS
  // ===========================================================================

  Future<void> playPrevious({int retryCount = 0}) async {
    if (playerProvider.currentLocalSong != null) {
      final previousSong = queueProvider.getPreviousSong();

      if (previousSong == null) {
        await seek(Duration.zero);
        await pause();
        return;
      }

      final previousIndex = queueProvider.currentIndex;

      final localSongs =
          playerProvider.currentLocalSong!['queue']
              as List<Map<String, dynamic>>?;

      if (localSongs != null &&
          previousIndex >= 0 &&
          previousIndex < localSongs.length) {
        final previousLocalSong = localSongs[previousIndex];

        final localPath = previousLocalSong['localPath']?.toString();

        if (localPath != null && localPath.isNotEmpty) {
          await playLocalAudioWithQueue(
            localPath,
            previousLocalSong,
            localSongs,
            previousIndex,
          );
        }
      }

      return;
    }

    final previousSong = queueProvider.getPreviousSong();

    if (previousSong != null) {
      await playSong(
        previousSong,
        maxRetries: _maxSongPlaybackAttempts,
        skipToNextOnFailure: false,
      );
    }
  }

  // ===========================================================================
  // QUEUE
  // ===========================================================================

  Future<void> setShuffleMode(bool enabled) async {}

  Future<void> setLoopMode(RepeatMode repeatMode) async {
    _loopMode = repeatMode;
  }

  Future<void> insertSongIntoPlaylist(int queueIndex, SongInfo song) async {}

  Future<void> moveSongInPlaylist(int fromQueueIndex, int toQueueIndex) async {}

  Future<void> removeFromPlaylist(int queueIndex) async {}

  // ===========================================================================
  // SLEEP TIMER
  // ===========================================================================

  Future<void> startSleepTimer(Duration duration, {bool fade = false}) async {
    await cancelSleepTimer();

    sleepTimerEnd = DateTime.now().add(duration);

    sleepTimerRemaining.value = duration;

    final box = await SettingsStorageService.getBox();

    await box.put('sleep_timer_end', sleepTimerEnd!.millisecondsSinceEpoch);

    await box.put('sleep_timer_fade', fade);

    sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final remaining = sleepTimerEnd!.difference(DateTime.now());

      if (remaining <= Duration.zero) {
        timer.cancel();

        sleepTimer = null;

        sleepTimerRemaining.value = null;

        sleepTimerEnd = null;

        await box.delete('sleep_timer_end');

        await box.delete('sleep_timer_fade');

        if (fade) {
          await fadeAndStop();
        } else {
          await pause();
        }
      } else {
        sleepTimerRemaining.value = remaining;
      }
    });
  }

  Future<void> startSleepTimerUntilEndOfTrack({bool fade = false}) async {
    final duration = _duration;

    final position = _position;

    if (duration != null) {
      final remaining = duration - position;

      if (remaining > Duration.zero) {
        await startSleepTimer(remaining, fade: fade);
      } else {
        if (fade) {
          await fadeAndStop();
        } else {
          await pause();
        }
      }
    }
  }

  Future<void> cancelSleepTimer() async {
    sleepTimer?.cancel();

    sleepTimer = null;

    sleepTimerEnd = null;

    sleepTimerRemaining.value = null;

    final box = await SettingsStorageService.getBox();

    await box.delete('sleep_timer_end');

    await box.delete('sleep_timer_fade');
  }

  Future<void> _restoreSleepTimerIfNeeded() async {
    final box = await SettingsStorageService.getBox();

    final endMillis = box.get('sleep_timer_end') as int?;

    final fade = (box.get('sleep_timer_fade') as bool?) ?? false;

    if (endMillis != null) {
      final end = DateTime.fromMillisecondsSinceEpoch(endMillis);

      final remaining = end.difference(DateTime.now());

      if (remaining > Duration.zero) {
        await startSleepTimer(remaining, fade: fade);
      } else {
        await box.delete('sleep_timer_end');

        await box.delete('sleep_timer_fade');
      }
    }
  }
  // ===========================================================================
  // FADE
  // ===========================================================================

  Future<void> fadeAndStop({
    int steps = 8,
    Duration stepDelay = const Duration(milliseconds: 200),
  }) async {
    final original = _volume;

    try {
      for (int i = 0; i < steps; i++) {
        final v = (original * (steps - i - 1) / steps).clamp(0.0, 1.5);

        await _mediaKitAdapter.setVolume(v);

        await Future.delayed(stepDelay);
      }
    } catch (_) {}

    await pause();

    await _mediaKitAdapter.setVolume(original);
  }

  // ===========================================================================
  // STATS
  // ===========================================================================

  Future<void> _recordCurrentPlaybackEnd() async {
    if (_currentStatsSongId != null &&
        _currentStatsSessionStartPosition != null) {
      final currentPosition = await getCurrentPosition();

      await statsProvider.recordPlayEnd(
        _currentStatsSongId,
        _currentStatsSongTitle,
        _currentStatsSongArtist,
        currentPosition.inSeconds,
      );

      _currentStatsSongId = null;

      _currentStatsSongTitle = null;

      _currentStatsSongArtist = null;

      _currentStatsSessionStartPosition = null;
    }
  }

  void _setupStatsOnPlayStateChange() {
    if (!_isPlaying) return;

    final currentSong = playerProvider.currentSong;

    if (currentSong != null &&
        !currentSong.isPodcast &&
        playerProvider.currentLocalSong == null) {
      _currentStatsSongId = currentSong.videoId;

      _currentStatsSongTitle = currentSong.name;

      _currentStatsSongArtist = currentSong.artists
          .map((a) => a.name)
          .join(', ');
    }
  }

  // ===========================================================================
  // AUDIO SESSION
  // ===========================================================================

  Future<void> _initializeAudioSession() async {
    try {
      _audioSession = await AudioSession.instance;

      await _audioSession!.configure(const AudioSessionConfiguration.music());

      debugPrint('[AudioSession] configured');

      _interruptionSubscription = _audioSession!.interruptionEventStream.listen(
        (event) async {
          await _handleAudioInterruption(event);
        },
      );

      _becomingNoisySubscription = _audioSession!.becomingNoisyEventStream
          .listen((_) async {
            debugPrint('[AudioSession] becoming noisy -> pause');

            _wasPlayingBeforeInterruption = false;

            _audioInterruptionActive = false;

            await pause();
          });
    } catch (e) {
      debugPrint('[AudioSession] initialization failed: $e');
    }
  }

  // ===========================================================================
  // INTERRUPTION HANDLER
  // ===========================================================================

  Future<void> _handleAudioInterruption(AudioInterruptionEvent event) async {
    if (_handlingInterruption) {
      debugPrint('[AudioSession] interruption already being handled');

      return;
    }

    _handlingInterruption = true;

    try {
      debugPrint(
        '[AudioSession] interruption: '
        'begin=${event.begin}, '
        'type=${event.type}',
      );

      if (event.begin) {
        _audioInterruptionActive = true;

        _wasPlayingBeforeInterruption = _isPlaying;

        debugPrint(
          '[AudioSession] interruption started; '
          'wasPlaying=$_wasPlayingBeforeInterruption',
        );

        switch (event.type) {
          case AudioInterruptionType.duck:
            await _pauseForInterruption();
            break;

          case AudioInterruptionType.pause:
            await _pauseForInterruption();
            break;

          case AudioInterruptionType.unknown:
            await _pauseForInterruption();
            break;
        }
      } else {
        debugPrint(
          '[AudioSession] interruption ended; '
          'wasPlaying=$_wasPlayingBeforeInterruption',
        );

        _audioInterruptionActive = false;

        if (_wasPlayingBeforeInterruption) {
          _scheduleResumeAfterInterruption();
        }
      }
    } catch (e) {
      debugPrint('[AudioSession] interruption handling error: $e');
    } finally {
      _handlingInterruption = false;
    }
  }

  // ===========================================================================
  // PAUSE FOR INTERRUPTION
  // ===========================================================================

  Future<void> _pauseForInterruption() async {
    debugPrint('[AudioSession] _pauseForInterruption()');

    try {
      await _mediaKitAdapter.pause();

      _isPlaying = false;

      _processingState = ProcessingState.ready;

      _emitState();

      debugPrint('[AudioSession] paused for interruption');
    } catch (e) {
      debugPrint('[AudioSession] failed to pause for interruption: $e');
    }
  }

  // ===========================================================================
  // RESUME AFTER INTERRUPTION
  // ===========================================================================

  void _scheduleResumeAfterInterruption() {
    if (_resumeAfterInterruptionScheduled) {
      return;
    }

    _resumeAfterInterruptionScheduled = true;

    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 250), () async {
        try {
          if (!_wasPlayingBeforeInterruption) {
            return;
          }

          debugPrint('[AudioSession] attempting automatic resume');

          final activated = await _setAudioSessionActive(true);

          debugPrint(
            '[AudioSession] audio session reactivated: '
            '$activated',
          );

          if (!_wasPlayingBeforeInterruption) {
            return;
          }

          // Never resume a stale track: media_kit may still hold a previous
          // song if the current one failed to load.
          final currentSong = playerProvider.currentSong;
          final hasLocalSong = playerProvider.currentLocalSong != null;

          if (!hasLocalSong &&
              (currentSong == null || _loadedSongId != currentSong.videoId)) {
            debugPrint(
              '[AudioSession] skipping resume: no matching loaded track',
            );
            return;
          }

          await _mediaKitAdapter.play();

          _isPlaying = true;

          _processingState = ProcessingState.ready;

          _emitState();

          debugPrint('[AudioSession] playback resumed after interruption');
        } catch (e) {
          debugPrint('[AudioSession] automatic resume failed: $e');
        } finally {
          _resumeAfterInterruptionScheduled = false;

          _wasPlayingBeforeInterruption = false;
        }
      }),
    );
  }

  // ===========================================================================
  // ACTIVATE AUDIO SESSION
  // ===========================================================================

  Future<bool> _setAudioSessionActive(bool active) async {
    if (_audioSession == null) {
      debugPrint('[AudioSession] no audio session');

      return false;
    }

    try {
      debugPrint('[AudioSession] setActive($active)');

      final result = await _audioSession!.setActive(active);

      debugPrint('[AudioSession] setActive($active) -> $result');

      return result;
    } catch (e) {
      debugPrint('[AudioSession] setActive($active) failed: $e');

      return false;
    }
  }

  // ===========================================================================
  // COMPLETION
  // ===========================================================================

  Future<void> _handlePlaybackCompletion() async {
    if (_isHandlingCompletion || _mediaKitAdapter.isCrossfading) {
      return;
    }

    _isHandlingCompletion = true;

    try {
      await _recordCurrentPlaybackEnd();

      if (_loopMode == RepeatMode.one) {
        await seek(Duration.zero);

        await play();

        return;
      }

      if (queueProvider.hasNext || queueProvider.isRepeatEnabled) {
        final nextSong = queueProvider.peekNext();

        if (nextSong != null &&
            _prebufferedSong != null &&
            _prebufferedSong!.videoId == nextSong.videoId &&
            _mediaKitAdapter.isNextTrackReady) {
          queueProvider.getNextSong();

          isExplicitlySettingSong = true;

          playerProvider.setCurrentSong(nextSong);

          final swapped = await _mediaKitAdapter.swapToPrebuffered();

          if (swapped) {
            _loadedSongId = nextSong.videoId;

            if (GetIt.I.isRegistered<EqualizerService>()) {
              unawaited(
                GetIt.I<EqualizerService>().bindPlayer(_mediaKitAdapter),
              );
            }

            _processingState = ProcessingState.ready;

            _duration = nextSong.duration;

            _durationController.add(_duration);

            _emitState();

            if (!nextSong.isPodcast) {
              _currentStatsSongId = nextSong.videoId;

              _currentStatsSongTitle = nextSong.name;

              _currentStatsSongArtist = nextSong.artists
                  .map((a) => a.name)
                  .join(', ');

              _currentStatsSessionStartPosition = 0;

              statsProvider.recordPlayStart(
                _currentStatsSongId!,
                _currentStatsSongTitle!,
                _currentStatsSongArtist!,
                0,
              );
            } else {
              _currentStatsSongId = null;
              _currentStatsSongTitle = null;
              _currentStatsSongArtist = null;
              _currentStatsSessionStartPosition = null;
            }

            updateBackgroundColor(
              nextSong.thumbnails.isNotEmpty
                  ? nextSong.thumbnails.first.url
                  : null,
            );

            _prebufferStarted = false;

            _prebufferedSong = null;

            await QueueStorage.clearPosition();

            isExplicitlySettingSong = false;

            return;
          }

          isExplicitlySettingSong = false;
        }

        _prebufferStarted = false;

        _prebufferedSong = null;

        // IMPORTANT:
        //
        // playNext() now uses the 2-attempt
        // failure handling.
        //
        // If the next song is unavailable,
        // it automatically advances again.
        await playNext();
      } else {
        await seek(Duration.zero);

        await pause();
      }
    } finally {
      _isHandlingCompletion = false;
    }
  }

  // ===========================================================================
  // PREBUFFER
  // ===========================================================================

  Future<void> _prefetchNextStream(SongInfo song, int generation) async {
    if (!_isCurrentPlayback(generation) ||
        playerProvider.currentLocalSong != null ||
        song.isPodcast ||
        song.audioUrl?.trim().isNotEmpty == true) {
      return;
    }

    try {
      await _audioUrlService.getAudioUrl(song, isPreloading: true);
    } catch (error) {
      debugPrint('[Prebuffer] URL prefetch failed for ${song.videoId}: $error');
    }
  }

  void _checkAndTriggerPrebuffer(Duration position, Duration? duration) {
    if (_prebufferStarted) {
      return;
    }

    if (duration == null || duration == Duration.zero) {
      return;
    }

    if (!_isPlaying) {
      return;
    }

    try {
      final settings = GetIt.I<SettingsProvider>();

      if (!settings.gaplessPlaybackEnabled && !settings.crossfadeEnabled) {
        return;
      }
    } catch (_) {
      return;
    }

    if (_loopMode == RepeatMode.one) {
      return;
    }

    final remaining = duration - position;

    int prebufferThreshold = _prebufferThresholdSeconds;

    try {
      final crossfadeSeconds = GetIt.I<SettingsProvider>().crossfadeDuration;

      if (crossfadeSeconds + 5 > prebufferThreshold) {
        prebufferThreshold = crossfadeSeconds + 5;
      }
    } catch (_) {}

    if (remaining.inSeconds <= prebufferThreshold && remaining.inSeconds > 0) {
      final nextSong = queueProvider.peekNext();

      if (nextSong == null) {
        return;
      }

      if (playerProvider.currentLocalSong != null) {
        return;
      }

      _prebufferStarted = true;

      _prebufferNextTrack(nextSong);
    }

    _checkAndTriggerCrossfade(remaining);
  }

  void _checkAndTriggerCrossfade(Duration remaining) {
    if (_mediaKitAdapter.isCrossfading) {
      return;
    }

    if (remaining <= Duration.zero) {
      return;
    }

    if (!_isPlaying) {
      return;
    }

    if (_loopMode == RepeatMode.one) {
      return;
    }

    if (!_prebufferStarted || _prebufferedSong == null) {
      return;
    }

    if (!_mediaKitAdapter.isNextTrackReady) {
      return;
    }

    int crossfadeSeconds;

    try {
      final settings = GetIt.I<SettingsProvider>();

      if (!settings.crossfadeEnabled) {
        return;
      }

      crossfadeSeconds = settings.crossfadeDuration;
    } catch (_) {
      return;
    }

    if (remaining.inSeconds > crossfadeSeconds) {
      return;
    }

    final nextSong = queueProvider.peekNext();

    if (nextSong == null) {
      return;
    }

    if (playerProvider.currentLocalSong != null) {
      return;
    }

    if (_prebufferedSong!.videoId != nextSong.videoId) {
      return;
    }

    unawaited(_startCrossfade(nextSong, Duration(seconds: crossfadeSeconds)));
  }

  Future<void> _startCrossfade(SongInfo nextSong, Duration duration) async {
    if (_mediaKitAdapter.isCrossfading) {
      return;
    }

    debugPrint(
      '[Crossfade] Starting ${duration.inSeconds}s fade to '
      '${nextSong.name}',
    );

    await _recordCurrentPlaybackEnd();

    final swapped = await _mediaKitAdapter.crossfadeToPrebuffered(
      targetVolume: _volume,
      duration: duration,
    );

    if (!swapped) {
      debugPrint('[Crossfade] Swap failed; normal completion will take over');
      return;
    }

    try {
      queueProvider.getNextSong();

      isExplicitlySettingSong = true;

      playerProvider.setCurrentSong(nextSong);

      if (GetIt.I.isRegistered<EqualizerService>()) {
        unawaited(GetIt.I<EqualizerService>().bindPlayer(_mediaKitAdapter));
      }

      _processingState = ProcessingState.ready;

      _duration = nextSong.duration;

      _durationController.add(_duration);

      _emitState();

      if (!nextSong.isPodcast) {
        _currentStatsSongId = nextSong.videoId;

        _currentStatsSongTitle = nextSong.name;

        _currentStatsSongArtist = nextSong.artists
            .map((a) => a.name)
            .join(', ');

        _currentStatsSessionStartPosition = 0;

        statsProvider.recordPlayStart(
          _currentStatsSongId!,
          _currentStatsSongTitle!,
          _currentStatsSongArtist!,
          0,
        );
      } else {
        _currentStatsSongId = null;
        _currentStatsSongTitle = null;
        _currentStatsSongArtist = null;
        _currentStatsSessionStartPosition = null;
      }

      updateBackgroundColor(
        nextSong.thumbnails.isNotEmpty ? nextSong.thumbnails.first.url : null,
      );

      _prebufferStarted = false;

      _prebufferedSong = null;

      await QueueStorage.clearPosition();

      isExplicitlySettingSong = false;
    } catch (e) {
      debugPrint('[Crossfade] Post-swap handling failed: $e');

      isExplicitlySettingSong = false;

      await playNext();
    }
  }

  Future<void> _prebufferNextTrack(SongInfo song) async {
    try {
      debugPrint(
        '[Prebuffer] Starting prebuffer for: '
        '${song.name}',
      );

      _prebufferedSong = song;

      final settingsProvider = GetIt.I<SettingsProvider>();

      final isTempCacheEnabled =
          settingsProvider.audioCacheEnabled && !song.isPodcast;

      final directUrl = song.audioUrl?.trim();

      if (directUrl != null && directUrl.isNotEmpty) {
        await _mediaKitAdapter.prebufferUri(directUrl, volume: _volume);
      } else {
        final downloadedPath = await downloadProvider.getDownloadedSongPath(
          song.videoId,
        );

        if (downloadedPath != null) {
          await _mediaKitAdapter.prebufferPath(downloadedPath, volume: _volume);
        } else {
          final cachedFile = isTempCacheEnabled
              ? await _tempAudioCacheService.getCachedFile(song)
              : null;

          if (cachedFile != null) {
            await _mediaKitAdapter.prebufferPath(
              cachedFile.path,
              volume: _volume,
            );
          } else {
            final audioData = await _audioUrlService.getAudioUrl(
              song,
              isPreloading: true,
            );

            final audioUrl = audioData?['url'] as String?;

            if (audioUrl == null) {
              debugPrint(
                '[Prebuffer] Could not resolve URL for '
                '${song.name}',
              );

              _prebufferedSong = null;

              return;
            }

            await _mediaKitAdapter.prebufferUri(audioUrl, volume: _volume);

            if (isTempCacheEnabled) {
              unawaited(() async {
                try {
                  await _tempAudioCacheService.downloadAndCacheFile(
                    audioUrl,
                    song,
                  );
                } catch (_) {
                  // Background caching is best-effort.
                }
              }());
            }
          }
        }
      }

      if (GetIt.I.isRegistered<EqualizerService>()) {
        try {
          final eqService = GetIt.I<EqualizerService>();

          final graph = eqService.equalizerEnabled
              ? eqService.buildFilterGraph()
              : '';

          await _mediaKitAdapter.applyFilterGraphToNextPlayer(graph);
        } catch (_) {}
      }

      debugPrint('[Prebuffer] Ready: ${song.name}');
    } catch (e) {
      debugPrint('[Prebuffer] Error: $e');

      _prebufferedSong = null;
    }
  }

  // ===========================================================================
  // BACKGROUND COLOR
  // ===========================================================================

  Future<void> updateBackgroundColor(String? thumbnailUrl) async {
    final palette = await ColorPaletteService.generatePaletteColors(
      thumbnailUrl ?? '',
    );

    backgroundColorNotifier.value = palette.first;
    backgroundPaletteNotifier.value = palette;
  }

  // ===========================================================================
  // DEFAULT ARTWORK
  // ===========================================================================

  Future<Uri> getDefaultArtworkUri() async {
    try {
      final dir = Directory.systemTemp;

      return Uri.file('${dir.path}/app_icon.png');
    } catch (_) {
      return Uri.parse(
        'https://dummyimage.com/600x400/ff0000/ffffff&text=Artwork',
      );
    }
  }

  // ===========================================================================
  // DISPOSE
  // ===========================================================================

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;

    await _recordCurrentPlaybackEnd();

    await _stopPositionSaveTimer();

    await _setAudioSessionActive(false);

    sleepTimer?.cancel();

    _bufferingTimeoutTimer?.cancel();

    await _playingSubscription?.cancel();

    await _positionSubscription?.cancel();

    await _durationSubscription?.cancel();

    await _bufferSubscription?.cancel();

    await _completedSubscription?.cancel();

    await _bufferingSubscription?.cancel();

    await _interruptionSubscription?.cancel();

    await _becomingNoisySubscription?.cancel();

    await _playerStateController.close();

    await _positionController.close();

    await _durationController.close();

    await _bufferedController.close();

    await _playingController.close();

    _prebufferStarted = false;

    _prebufferedSong = null;

    await _mediaKitAdapter.dispose();

    AudioUrlIsolate.cancelAllRequests().catchError((_) {});
  }
}
