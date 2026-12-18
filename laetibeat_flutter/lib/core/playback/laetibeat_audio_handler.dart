import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:path_provider/path_provider.dart';
import 'package:laetibeat/features/player/player_provider.dart';

/// 把现有 PlayerNotifier 桥接到系统媒体服务（Android 通知 / Linux MPRIS）。
class LaetibeatAudioHandler extends BaseAudioHandler {
  LaetibeatAudioHandler(this._container) {
    _subscription = _container.listen<PlayerState>(
      playerProvider,
      (PlayerState? previous, PlayerState next) => _sync(next),
      fireImmediately: true,
    );
  }

  final ProviderContainer _container;
  ProviderSubscription<PlayerState>? _subscription;

  String? _lastTrackIdentity;
  String? _lastArtworkKey;
  Uri? _lastArtworkUri;
  MediaItem? _lastMediaItem;
  String? _lastPlaybackKey;
  DateTime _lastPositionBroadcast = DateTime.fromMillisecondsSinceEpoch(0);

  /// 上一次同步过的队列 List 引用。
  ///
  /// `_sync` 会被 position 的每一次 tick 触发（每秒数次）。之前用
  /// `queue.map(id).join()` 做签名，长队列（整库 1 万首）时等于每秒数次
  /// 分配几百 KB 字符串。PlayerState.copyWith 复用同一个队列 List，只有
  /// load / insertNext 才会生成新 List，所以引用比较是 O(1) 且足够的。
  List<rust.UiTrack>? _lastQueue;

  PlayerNotifier get _player => _container.read(playerProvider.notifier);

  void _sync(PlayerState state) {
    final track = state.current;
    final identity = track == null ? null : _trackIdentity(track);
    var queueNeedsSync = !identical(state.queue, _lastQueue);

    if (identity != _lastTrackIdentity) {
      _lastTrackIdentity = identity;
      _lastArtworkKey = null;
      _lastArtworkUri = null;
      queueNeedsSync = true;
      if (track == null) {
        _publishMediaItem(null);
      }
    }

    if (track != null) {
      final metadataItem = _mediaItemFor(
        track,
        state.duration,
        artUri: _lastArtworkUri,
      );
      if (!_sameMediaMetadata(_lastMediaItem, metadataItem)) {
        queueNeedsSync = true;
      }
      _publishMediaItem(metadataItem);

      final artworkKey = _artworkKey(track);
      if (artworkKey != _lastArtworkKey) {
        _lastArtworkKey = artworkKey;
        _lastArtworkUri = null;
        _publishMediaItem(_mediaItemFor(track, state.duration));
        unawaited(_updateArtwork(track, identity!, artworkKey));
      }
    }

    if (queueNeedsSync) {
      _lastQueue = state.queue;
      final currentIdentity = identity;
      queue.add(
        state.queue
            .map(
              (rust.UiTrack track) => _mediaItemFor(
                track,
                _trackIdentity(track) == currentIdentity
                    ? state.duration
                    : null,
              ),
            )
            .toList(growable: false),
      );
    }

    final playbackKey = [
      identity ?? '',
      state.isPlaying,
      state.duration.inMilliseconds,
      state.currentIndex,
      state.shuffle,
      state.repeatMode.name,
      state.phase.name,
    ].join('\u0000');
    final now = DateTime.now();
    final positionChanged =
        now.difference(_lastPositionBroadcast) >= const Duration(seconds: 1);
    if (playbackKey != _lastPlaybackKey || positionChanged) {
      _lastPlaybackKey = playbackKey;
      _lastPositionBroadcast = now;
      playbackState.add(
        PlaybackState(
          controls: [
            MediaControl.skipToPrevious,
            state.isPlaying ? MediaControl.pause : MediaControl.play,
            MediaControl.skipToNext,
          ],
          systemActions: const <MediaAction>{
            MediaAction.seek,
            MediaAction.seekForward,
            MediaAction.seekBackward,
          },
          androidCompactActionIndices: const <int>[0, 1, 2],
          processingState: track == null
              ? AudioProcessingState.idle
              : _processingState(state.phase),
          playing: state.isPlaying,
          updatePosition: state.position,
          bufferedPosition: state.bufferedPosition > state.position
              ? state.bufferedPosition
              : state.position,
          speed: 1.0,
          queueIndex: state.queue.isEmpty ? null : state.currentIndex,
          repeatMode: _repeatMode(state.repeatMode),
          shuffleMode: state.shuffle
              ? AudioServiceShuffleMode.all
              : AudioServiceShuffleMode.none,
          errorMessage: state.phase == PlaybackPhase.error
              ? state.errorMessage
              : null,
        ),
      );
    }
  }

  MediaItem _mediaItemFor(
    rust.UiTrack track,
    Duration? engineDuration, {
    Uri? artUri,
  }) {
    final fallback = _durationOf(track);
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      duration: engineDuration != null && engineDuration > Duration.zero
          ? engineDuration
          : fallback,
      artUri: artUri,
      extras: <String, Object?>{
        'source': track.source,
        'sourceId': track.sourceId,
      },
    );
  }

  void _publishMediaItem(MediaItem? item) {
    if (_sameMediaItem(_lastMediaItem, item)) return;
    _lastMediaItem = item;
    mediaItem.add(item);
  }

  Future<void> _updateArtwork(
    rust.UiTrack track,
    String identity,
    String artworkKey,
  ) async {
    try {
      final bytes = await _container.read(trackCoverProvider(track).future);
      if (bytes == null || bytes.isEmpty) return;

      if (_lastTrackIdentity != identity || _lastArtworkKey != artworkKey) {
        return;
      }
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/laetibeat_audio_art_${artworkKey.hashCode}.img',
      );
      await file.writeAsBytes(bytes, flush: true);
      final state = _container.read(playerProvider);
      final current = state.current;
      if (_trackIdentity(current) != identity ||
          _lastArtworkKey != artworkKey) {
        return;
      }
      _lastArtworkUri = file.uri;
      _publishMediaItem(
        _mediaItemFor(current!, state.duration, artUri: file.uri),
      );
    } catch (error) {
      debugPrint('媒体通知封面更新失败 (${track.source}): $error');
    }
  }

  static String _trackIdentity(rust.UiTrack? track) {
    if (track == null) return '';
    return '${track.source}\u0000${track.sourceId}\u0000${track.id}';
  }

  static String _artworkKey(rust.UiTrack track) {
    return '${_trackIdentity(track)}\u0000${track.coverId ?? ''}';
  }

  static bool _sameMediaMetadata(MediaItem? a, MediaItem b) {
    return a != null &&
        a.id == b.id &&
        a.title == b.title &&
        a.artist == b.artist &&
        a.album == b.album &&
        a.duration == b.duration &&
        a.extras?['source'] == b.extras?['source'] &&
        a.extras?['sourceId'] == b.extras?['sourceId'];
  }

  static bool _sameMediaItem(MediaItem? a, MediaItem? b) {
    if (a == null || b == null) return a == b;
    return _sameMediaMetadata(a, b) && a.artUri == b.artUri;
  }

  static Duration _durationOf(rust.UiTrack track) {
    final parts = track.duration.split(':');
    if (parts.length == 2) {
      final minutes = int.tryParse(parts[0]);
      final seconds = int.tryParse(parts[1]);
      if (minutes != null && seconds != null) {
        return Duration(minutes: minutes, seconds: seconds);
      }
    }
    return Duration.zero;
  }

  static AudioProcessingState _processingState(PlaybackPhase phase) {
    return switch (phase) {
      PlaybackPhase.idle => AudioProcessingState.idle,
      PlaybackPhase.loading => AudioProcessingState.loading,
      PlaybackPhase.buffering => AudioProcessingState.buffering,
      PlaybackPhase.ready => AudioProcessingState.ready,
      PlaybackPhase.completed => AudioProcessingState.completed,
      PlaybackPhase.error => AudioProcessingState.error,
    };
  }

  static AudioServiceRepeatMode _repeatMode(PlaybackRepeatMode mode) {
    return switch (mode) {
      PlaybackRepeatMode.off => AudioServiceRepeatMode.none,
      PlaybackRepeatMode.single => AudioServiceRepeatMode.one,
      PlaybackRepeatMode.all => AudioServiceRepeatMode.all,
    };
  }

  @override
  Future<void> play() async {
    await _player.resume();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    _player.next();
  }

  @override
  Future<void> skipToPrevious() async {
    _player.prev();
  }

  @override
  Future<void> fastForward() async {
    final position = _container.read(playerProvider).position;
    _player.seek(position + const Duration(seconds: 10));
  }

  @override
  Future<void> rewind() async {
    final position = _container.read(playerProvider).position;
    _player.seek(position - const Duration(seconds: 10));
  }

  Future<void> disposeHandler() async {
    _subscription?.close();
  }
}
