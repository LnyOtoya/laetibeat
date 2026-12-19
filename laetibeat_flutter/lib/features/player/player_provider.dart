import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/lx.dart' as rust_lx;
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/src/rust/api/subsonic.dart' as rust_subsonic;

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import '../settings/persistence.dart';
import '../library/subsonic_provider.dart';
import '../home/recommendation_provider.dart';
import '../settings/bass_settings.dart';
import '../settings/dynamics_settings.dart';
import '../settings/equalizer_settings.dart';
import '../settings/fade_settings.dart';
import '../settings/gapless_settings.dart';
import '../settings/loudness_settings.dart';
import '../settings/lx_settings.dart';
import '../settings/mode_host.dart';
import '../settings/mseb_settings.dart';
import '../settings/spatial_settings.dart';
import '../online/online_provider.dart';
import '../online/online_settings.dart';
import '../../core/playback/playback_backend.dart';
import 'playback_session_tracker.dart';
import '../online/lx_track.dart';
import '../online/lx_search_provider.dart';
import 'playback_stats.dart';

//播放状态:当前曲目/播放中/进度/来源/队列
//三页右侧播放面板 + 全屏页都读同一份,保证"相互联系"
class PlayerState {
  final List<rust.UiTrack> queue;
  final int currentIndex;
  final bool isPlaying;

  /// 当前曲目是否只是试听片段（网易云未登录/无会员）。
  final bool isPreview;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final PlaybackPhase phase;
  final String source; //播放来源(如'曲目'/'recently add'),由启动播放处设置

  /// 当前音频输出设备
  final AudioDeviceInfo? audioDevice;

  /// 当前可用音频设备列表
  final List<AudioDeviceInfo> audioDevices;

  /// 当前媒体音频参数(声道/采样率)
  final AudioParamsInfo? audioParams;

  /// 当前媒体音频码率(Kbps)
  final double? audioBitrate;

  /// 是否随机播放(打乱队列顺序切下一首)
  final bool shuffle;

  /// 当前重复模式(顺序/单曲/列表)
  final PlaybackRepeatMode repeatMode;

  /// 最近一次播放错误，供全局 SnackBar 提示；成功后清空。
  final String? errorMessage;

  const PlayerState({
    this.queue = const <rust.UiTrack>[],
    this.currentIndex = 0,
    this.isPlaying = false,
    this.isPreview = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.phase = PlaybackPhase.idle,
    this.source = '曲目',
    this.audioDevice,
    this.audioDevices = const <AudioDeviceInfo>[],
    this.audioParams,
    this.audioBitrate,
    this.shuffle = false,
    this.repeatMode = PlaybackRepeatMode.off,
    this.errorMessage,
  });

  rust.UiTrack? get current => queue.isEmpty ? null : queue[currentIndex];

  /// copyWith 的"未传参"哨兵:用于区分"没传这个参数"与"显式传入 null"。
  /// audioDevice / audioParams / audioBitrate 允许为 null,引擎清空时
  /// 必须能把旧值清掉,否则会继续显示上一首的码率/参数。
  static const Object _unset = Object();

  PlayerState copyWith({
    List<rust.UiTrack>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isPreview,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    PlaybackPhase? phase,
    String? source,
    Object? audioDevice = _unset,
    List<AudioDeviceInfo>? audioDevices,
    Object? audioParams = _unset,
    Object? audioBitrate = _unset,
    bool? shuffle,
    PlaybackRepeatMode? repeatMode,
    Object? errorMessage = _unset,
  }) {
    return PlayerState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isPreview: isPreview ?? this.isPreview,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      phase: phase ?? this.phase,
      source: source ?? this.source,
      audioDevice: identical(audioDevice, _unset)
          ? this.audioDevice
          : audioDevice as AudioDeviceInfo?,
      audioDevices: audioDevices ?? this.audioDevices,
      audioParams: identical(audioParams, _unset)
          ? this.audioParams
          : audioParams as AudioParamsInfo?,
      audioBitrate: identical(audioBitrate, _unset)
          ? this.audioBitrate
          : audioBitrate as double?,
      shuffle: shuffle ?? this.shuffle,
      repeatMode: repeatMode ?? this.repeatMode,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

/// 重复模式:off=顺序播完即停, single=单曲循环, all=列表循环
enum PlaybackRepeatMode { off, single, all }

class _LxUrlCacheEntry {
  const _LxUrlCacheEntry(this.url, this.expiresAt);

  final String url;
  final DateTime expiresAt;
}

class _PreparedGaplessNext {
  const _PreparedGaplessNext({
    required this.token,
    required this.queueIndex,
    required this.uiTrack,
    required this.generation,
    required this.startsNewShuffleRound,
    this.playbackTrack,
  });

  final String token;
  final int queueIndex;
  final rust.UiTrack uiTrack;
  final int generation;
  final bool startsNewShuffleRound;
  final PlaybackTrack? playbackTrack;

  _PreparedGaplessNext withPlaybackTrack(PlaybackTrack track) {
    return _PreparedGaplessNext(
      token: token,
      queueIndex: queueIndex,
      uiTrack: uiTrack,
      generation: generation,
      startsNewShuffleRound: startsNewShuffleRound,
      playbackTrack: track,
    );
  }
}

class PlayerNotifier extends Notifier<PlayerState> {
  static const Duration _lxUrlTtl = Duration(minutes: 5);
  static const int _maxAutoSkips = 3;
  static const int _maxPlaybackRetries = 3;

  int _autoSkipCount = 0;
  bool _handlingFailure = false;
  String? _engineRetryTrackKey;

  /// LX URLs are short-lived and source resolution is expensive. Keep only a
  /// small in-memory cache; expired URLs are re-resolved before playback.
  final Map<String, _LxUrlCacheEntry> _lxUrlCache =
      <String, _LxUrlCacheEntry>{};

  //真实播放后端(mpv_audio_kit)。只通过这一层接口驱动,不直接碰引擎。
  late final PlaybackBackend _backend;

  /// 播放会话统计
  late final PlaybackSessionTracker _sessionTracker;
  final List<StreamSubscription> _subs = [];

  /// 随机播放选曲用
  final Random _random = Random();

  /// 本轮随机播放已经过的队列索引;用于保证 off 模式每首只播一次
  final Set<int> _shuffleVisited = <int>{};

  /// 引擎里是否已装载当前曲目。启动恢复时只恢复队列与进度,
  /// 首次播放/seek 时再懒加载,避免启动就占用音频设备。
  bool _mediaLoaded = false;

  bool _currentNeteaseScrobbleEligible = false;
  String? _currentPlaybackOrigin;

  /// 尚未交给引擎的恢复进度
  Duration _pendingPosition = Duration.zero;

  /// 防止恢复时连点播放触发多次装载
  bool _loadingMedia = false;

  /// 正在解析/装载某首曲目（准备播放中）。此时点击暂停应取消本次装载，
  /// 且旧曲暂停产生的 playing=false 不应覆盖正在装载的状态。
  bool _preparingPlayback = false;

  // 每次打开曲目递增;异步解析远端 URL 时用于丢弃过期结果
  int _openGeneration = 0;

  //无缝播放：当前曲目 token、预装载下一首与串行解析队列
  bool _gaplessEnabled = true;
  int _gaplessTokenSeq = 0;
  int _gaplessPrepSeq = 0;
  String? _currentPlaybackToken;
  _PreparedGaplessNext? _preparedGaplessNext;

  //淡入淡出：当前曲目在滤镜链上的淡入/淡出配置
  Duration _fadeInDuration = Duration.zero;
  Duration? _fadeOutStart;
  Duration? _fadeOutDuration;
  int _fadeCommandGeneration = 0;
  int? _fadeOutTrackGeneration;
  bool _wantsPlayback = false;

  bool _savingQueue = false;
  bool _queueSavePending = false;
  bool _savingState = false;
  bool _stateSavePending = false;

  /// 最近一次落盘的队列指纹,避免同一队列(如整库)每次点歌都重写大文件
  int? _lastSavedQueueSignature;

  @override
  PlayerState build() {
    _backend = ref.read(playbackBackendProvider);
    // 提前初始化并应用持久化的音效设置，避免启动后直到打开设置页才生效。
    ref.read(equalizerSettingsProvider);
    ref.read(msebSettingsProvider);
    ref.read(loudnessSettingsProvider);
    ref.read(bassEnhancementSettingsProvider);
    ref.read(spatialSettingsProvider);
    ref.read(dynamicsSettingsProvider);
    if (ref.read(equalizerSettingsProvider).enabled &&
        ref.read(msebSettingsProvider).enabled) {
      ref.read(msebSettingsProvider.notifier).setEnabled(false);
    }
    _gaplessEnabled = ref.read(gaplessSettingsProvider).enabled;
    ref.listen<bool>(
      gaplessSettingsProvider.select((settings) => settings.enabled),
      (bool? previous, bool next) => _onGaplessSettingChanged(next),
    );
    if (_backend case final GaplessPlaybackController controller) {
      _subs.add(
        controller.autoAdvancedTokenStream.listen(_onGaplessAutoAdvanced),
      );
    }
    ref.listen<FadeSettings>(
      fadeSettingsProvider,
      (FadeSettings? previous, FadeSettings next) =>
          _onFadeSettingsChanged(next),
    );
    _sessionTracker = PlaybackSessionTracker(
      // 直接从持久化设置读取当前音乐库目录,启动恢复时也不会拿到空 sourceId
      sourceId: () =>
          ref.read(sharedPreferencesProvider).getString(kMusicDirectoryKey) ??
          '',
      queueSource: () => state.source,
      onEvent: _recordPlayEvent,
    );

    // 订阅真实引擎的状态/进度流,彻底取代之前每秒跳一次的假 Timer
    _subs.add(_backend.positionStream.listen(_onPosition));
    _subs.add(_backend.durationStream.listen(_onDuration));
    _subs.add(_backend.playingStream.listen(_onPlaying));
    // 播完按重复模式处理:单曲循环重播当前曲,列表循环回到开头,
    // 顺序播放到最后一首则停在末尾,不再无条件 next(否则永远停不下来)。
    _subs.add(_backend.completedStream.listen((_) => _onCompleted()));
    // 设备/输出:当前渲染器、可用设备、声道参数
    _subs.add(
      _backend.audioDeviceStream.listen((d) {
        state = state.copyWith(audioDevice: d);
      }),
    );
    _subs.add(
      _backend.audioDevicesStream.listen((l) {
        state = state.copyWith(audioDevices: l);
      }),
    );
    _subs.add(
      _backend.audioParamsStream.listen((p) {
        state = state.copyWith(audioParams: p);
      }),
    );
    _subs.add(
      _backend.audioBitrateStream.listen((b) {
        state = state.copyWith(audioBitrate: b);
      }),
    );
    _subs.add(
      _backend.phaseStream.listen((phase) {
        // 错误后引擎可能紧接着发 idle；不要让通知栏状态把错误吞掉。
        if (state.phase == PlaybackPhase.error && phase == PlaybackPhase.idle) {
          return;
        }
        state = state.copyWith(phase: phase);
      }),
    );
    _subs.add(
      _backend.bufferedPositionStream.listen((position) {
        state = state.copyWith(bufferedPosition: position);
      }),
    );
    _subs.add(_backend.errorStream.listen(_onBackendError));

    ref.onDispose(() {
      _fadeCommandGeneration++;
      _wantsPlayback = false;
      for (final s in _subs) {
        s.cancel();
      }
      _subs.clear();
      unawaited(_backend.dispose());
    });

    // 启动恢复:有上次播放快照则恢复队列/当前曲/进度/模式,但保持暂停。
    // 引擎先不装载,首次播放时再由 _loadPendingAndPlay 懒加载。
    final snapshot = ref.read(initialPlaybackSnapshotProvider);
    if (snapshot != null && snapshot.queue.isNotEmpty) {
      final idx = snapshot.currentIndex.clamp(0, snapshot.queue.length - 1);
      final track = snapshot.queue[idx];
      _mediaLoaded = false;
      _pendingPosition = Duration.zero;
      _lastSavedQueueSignature = _queueSignature(snapshot.queue);
      if (snapshot.shuffle) {
        _resetShuffleHistory(idx);
      }
      return PlayerState(
        queue: snapshot.queue,
        currentIndex: idx,
        isPlaying: false,
        duration: _durationOf(track),
        source: snapshot.source,
        shuffle: snapshot.shuffle,
        repeatMode: _repeatModeFromName(snapshot.repeatMode),
      );
    }

    return const PlayerState(queue: [], isPlaying: false);
  }

  void _onPosition(Duration p) {
    if (state.queue.isEmpty) return; //空态不推进展示
    final total = state.duration;
    final clamped = (total > Duration.zero && p > total) ? total : p;
    state = state.copyWith(position: clamped);
    _sessionTracker.onPosition(clamped);
    _maybeFadeOutAtTrackEnd(clamped, total);
  }

  void _onDuration(Duration d) {
    state = state.copyWith(duration: d);
    _maybeFadeOutAtTrackEnd(state.position, d);
  }

  void _onPlaying(bool on) {
    if (!on && _preparingPlayback && _wantsPlayback) {
      // 切换曲目时旧曲/引擎暂停会产生 false；此时新曲仍在解析或装载，
      // 保持“准备播放”的暂停按钮状态，不要把用户意图误判为已暂停。
      return;
    }
    state = state.copyWith(isPlaying: on);
    _sessionTracker.onPlaying(on);
  }

  String _trackKey(rust.UiTrack track) =>
      '${track.source}\u0000${track.sourceId}\u0000${track.id}';

  void _onBackendError(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    final track = state.current;
    if (track == null) return;
    final key = _trackKey(track);
    if (_engineRetryTrackKey != key) {
      _engineRetryTrackKey = key;
      unawaited(_retryAfterEngineError(track, trimmed));
      return;
    }
    unawaited(_handlePlaybackFailure(track, StateError(trimmed)));
  }

  Future<void> _retryAfterEngineError(
    rust.UiTrack track,
    String message,
  ) async {
    if (state.current != track) return;
    debugPrint('播放引擎错误，准备重新解析并重试: $message');
    state = state.copyWith(isPlaying: false, phase: PlaybackPhase.error);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (state.current != track) return;
    if (track.source == 'lx') _invalidateLxUrl(track);
    await _openResolved(track, attempt: 1);
  }

  Future<void> _handlePlaybackFailure(rust.UiTrack track, Object error) async {
    if (_handlingFailure) return;
    _handlingFailure = true;
    try {
      final queue = state.queue;
      final index = state.currentIndex;
      final key = _trackKey(track);
      debugPrint('播放失败: $error; track=$key; autoSkips=$_autoSkipCount');
      if (queue.length > 1 && _autoSkipCount < _maxAutoSkips) {
        _autoSkipCount++;
        final next = (index + 1) % queue.length;
        play(next);
        return;
      }
      _mediaLoaded = false;
      _cancelGaplessPreparation();
      _currentPlaybackToken = null;
      await _clearFadeEffects();
      state = state.copyWith(
        isPlaying: false,
        phase: PlaybackPhase.error,
        errorMessage: _playbackErrorMessage(error),
      );
      try {
        await _backend.stop();
      } catch (_) {}
    } finally {
      _handlingFailure = false;
    }
  }

  /// 播放会话达到阈值后写入 Rust 统计库
  void _recordPlayEvent(PlaySessionEvent event) {
    unawaited(() async {
      try {
        await ref.read(playbackStatsServiceProvider).record(event);
        ref.read(statsRevisionProvider.notifier).bump();
        unawaited(ref.read(discoveryCacheServiceProvider).ensureToday());
      } catch (e) {
        debugPrint('记录播放事件失败: $e');
      }

      // 远端曲目同步上报给 Navidrome,失败不影响本地统计
      if (event.source == 'opensubsonic') {
        try {
          await rust_subsonic.subsonicScrobble(
            sourceId: event.sourceId,
            trackId: event.trackId,
            timeMs: event.startedAt,
            submission: true,
          );
        } catch (e) {
          debugPrint('上报 scrobble 失败: $e');
        }
      }

      if (event.source == 'netease' && event.neteaseScrobbleEligible) {
        try {
          final baseUrl = ref.read(onlineBaseUrlProvider);
          if (baseUrl.isEmpty) {
            throw StateError('网易云音源服务未配置');
          }
          final token = await ref.read(onlineTokenProvider.future);
          await rust_online.onlineScrobble(
            baseUrl: baseUrl,
            token: token,
            source: 'netease',
            trackId: event.trackId,
            playedSeconds: event.listenedMs ~/ 1000,
          );
        } catch (e) {
          debugPrint('上报网易云听歌记录失败: $e');
        }
      } else if (event.source == 'netease') {
        debugPrint('网易云试听或 LX 后备播放，不提交听歌记录');
      }
    }());
  }

  /// 远端曲目起播时上报 "now playing"
  void _reportNowPlaying(rust.UiTrack? track) {
    if (track == null ||
        track.source != 'opensubsonic' ||
        track.sourceId.isEmpty) {
      return;
    }
    unawaited(() async {
      try {
        await rust_subsonic.subsonicScrobble(
          sourceId: track.sourceId,
          trackId: track.id,
          timeMs: DateTime.now().millisecondsSinceEpoch,
          submission: false,
        );
      } catch (e) {
        debugPrint('上报 now playing 失败: $e');
      }
    }());
  }

  //播放/暂停切换:由真实引擎的实际状态决定,不再本地假翻
  Future<void> toggle() async {
    if (state.queue.isEmpty) return;
    if (state.isPlaying) {
      await _pauseImmediately();
      return;
    }
    // 启动恢复的队列尚未装载:先懒加载到上次进度再播放
    if (!_mediaLoaded) {
      await _loadPendingAndPlay();
      return;
    }
    // 顺序播完停在末尾后再次点播放:从头开始,而不是原地停在 EOF
    if (state.duration > Duration.zero && state.position >= state.duration) {
      await _backend.seek(Duration.zero);
      _pendingPosition = Duration.zero;
    }
    await _playImmediately();
  }

  //供外部(如 MPRIS)强制暂停
  Future<void> pause() async {
    if (state.queue.isEmpty || (!_mediaLoaded && !state.isPlaying)) return;
    await _pauseImmediately();
  }

  /// 供系统媒体服务停止播放；队列保留，下次播放重新装载。
  Future<void> stop() async {
    if (state.queue.isEmpty) return;
    _fadeCommandGeneration++;
    _wantsPlayback = false;
    _cancelGaplessPreparation();
    _currentPlaybackToken = null;
    await _backend.stop();
    _mediaLoaded = false;
    _pendingPosition = Duration.zero;
    await _clearFadeEffects();
    state = state.copyWith(
      isPlaying: false,
      position: Duration.zero,
      bufferedPosition: Duration.zero,
      phase: PlaybackPhase.idle,
    );
  }

  //切换音频输出设备
  Future<void> setAudioDevice(String id) => _backend.setAudioDevice(id);

  //供外部恢复播放(已播放则为空操作)
  Future<void> resume() async {
    if (state.queue.isEmpty) return;
    if (!_mediaLoaded) {
      await _loadPendingAndPlay();
      return;
    }
    await _playImmediately();
  }

  /// 恢复后首次播放:先把当前曲目以暂停状态装载,seek 到首次播放位置后再播放。
  /// 先 open(play:false) 再 seek,避免从曲首先响一下再跳转。
  Future<void> _loadPendingAndPlay() async {
    if (_loadingMedia) return;
    final track = state.current;
    if (track == null) return;

    _loadingMedia = true;
    _preparingPlayback = true;
    final generation = ++_openGeneration;
    final fadeCommandGeneration = ++_fadeCommandGeneration;
    _wantsPlayback = true;
    state = state.copyWith(isPlaying: true, errorMessage: null);
    _cancelGaplessPreparation();
    _currentPlaybackToken = null;
    try {
      final savedPosition = _pendingPosition;
      late final PlaybackTrack playbackTrack;
      var resolveAttempt = 0;
      while (true) {
        try {
          playbackTrack = await _resolveTrack(track);
          break;
        } catch (error) {
          if (generation != _openGeneration ||
              !_isCurrentPlaybackIntent(fadeCommandGeneration)) {
            return;
          }
          if (resolveAttempt >= _maxPlaybackRetries ||
              !_isRetryablePlaybackError(error)) {
            rethrow;
          }
          final delay = Duration(milliseconds: 500 * (1 << resolveAttempt));
          debugPrint(
            '恢复播放解析失败，${delay.inMilliseconds}ms 后重试 '
            '(${resolveAttempt + 1}/$_maxPlaybackRetries): $error',
          );
          if (track.source == 'lx') _invalidateLxUrl(track);
          await Future<void>.delayed(delay);
          if (generation != _openGeneration ||
              !_isCurrentPlaybackIntent(fadeCommandGeneration)) {
            return;
          }
          resolveAttempt++;
        }
      }
      if (generation != _openGeneration ||
          !_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        return;
      }
      _currentNeteaseScrobbleEligible = playbackTrack.isNeteaseScrobbleEligible;
      _currentPlaybackOrigin = playbackTrack.playbackOrigin;
      await _prepareFadeForOpen(withFadeIn: false);
      if (generation != _openGeneration ||
          !_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        return;
      }
      final currentToken = 'c${++_gaplessTokenSeq}';
      await _backend.open(
        playbackTrack.copyWith(token: currentToken),
        play: false,
      );
      if (generation != _openGeneration ||
          !_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        return;
      }
      _currentPlaybackToken = currentToken;
      _mediaLoaded = true;

      // 上次停在结尾(顺序播完)时,本次播放从头开始
      var resumeAt = savedPosition;
      final total = state.duration;
      if (total > Duration.zero && resumeAt >= total) {
        resumeAt = Duration.zero;
      }

      if (resumeAt > Duration.zero) {
        await _backend.seek(resumeAt);
      }
      if (generation != _openGeneration ||
          !_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        return;
      }
      state = state.copyWith(
        position: resumeAt,
        duration: state.duration > Duration.zero
            ? state.duration
            : _durationOf(track),
        isPreview: playbackTrack.isPreview,
        isPlaying: true,
        errorMessage: null,
      );
      // 真正开始播放时才开启统计会话(懒加载恢复不算播放)
      _sessionTracker.onTrackChanged(track);
      _sessionTracker.setNeteaseScrobbleEligible(
        _currentNeteaseScrobbleEligible,
      );
      _sessionTracker.setPlaybackOrigin(_currentPlaybackOrigin);
      _sessionTracker.onSeek(resumeAt);
      await _playAfterOpen(fadeCommandGeneration);
      if (generation != _openGeneration) return;
      _reportNowPlaying(track);
      _scheduleGaplessPrepare();
      _pendingPosition = Duration.zero;
    } catch (e) {
      if (generation == _openGeneration) {
        debugPrint('恢复播放失败: $e');
        _mediaLoaded = false;
        _cancelGaplessPreparation();
        _currentPlaybackToken = null;
        await _clearFadeEffects();
        state = state.copyWith(
          isPlaying: false,
          phase: PlaybackPhase.error,
          errorMessage: _playbackErrorMessage(e),
        );
        try {
          await _backend.stop();
        } catch (_) {}
      }
    } finally {
      if (generation == _openGeneration) {
        _loadingMedia = false;
        _preparingPlayback = false;
      }
    }
  }

  //播放队列中指定曲目,同时记录来源
  void play(int index, {String? source}) {
    final queue = state.queue;
    if (queue.isEmpty) return;
    final idx = (index + queue.length) % queue.length;
    _openAndPlay(idx, source ?? state.source);
  }

  //用真实扫描到的曲目整体替换队列并从 startIndex 开始播放
  //shuffle 传 null 时保持当前随机状态,传值则同时切换随机模式
  void load(
    List<rust.UiTrack> tracks,
    int startIndex, {
    String? source,
    bool? shuffle,
  }) {
    if (tracks.isEmpty) return;
    final idx = (startIndex + tracks.length) % tracks.length;
    state = state.copyWith(
      queue: List<rust.UiTrack>.of(tracks),
      currentIndex: idx,
      isPlaying: true,
      isPreview: false,
      position: Duration.zero,
      duration: _durationOf(tracks[idx]),
      source: source ?? state.source,
      shuffle: shuffle,
      // 换曲先清空上一首的音频参数/码率,等新曲的引擎数据到达再填充,
      // 避免面板短暂显示上一首的信息。
      audioParams: null,
      audioBitrate: null,
      errorMessage: null,
    );
    // 队列已变化:随机轮次从当前起播曲目重新开始
    if (state.shuffle) {
      _resetShuffleHistory(idx);
    } else {
      _shuffleVisited.clear();
    }
    _mediaLoaded = true;
    _pendingPosition = Duration.zero;
    _currentNeteaseScrobbleEligible = false;
    _currentPlaybackOrigin = null;
    _engineRetryTrackKey = null;
    _sessionTracker.onTrackChanged(tracks[idx]);
    unawaited(_openResolved(tracks[idx]));
    // 队列内容变化才写队列文件;状态文件另写
    unawaited(_saveQueue());
    unawaited(_saveState());
  }

  /// 将曲目追加到播放队列末尾；队列为空时直接开始播放。
  void addToQueue(List<rust.UiTrack> tracks) {
    if (tracks.isEmpty) return;
    if (state.queue.isEmpty) {
      load(tracks, 0, source: state.source);
      return;
    }
    state = state.copyWith(queue: <rust.UiTrack>[...state.queue, ...tracks]);
    unawaited(_saveQueue());
    _invalidateGaplessNext();
  }

  /// 将曲目插入到当前曲目之后，作为下一首播放。
  void insertNext(List<rust.UiTrack> tracks) {
    if (tracks.isEmpty) return;
    if (state.queue.isEmpty) {
      load(tracks, 0, source: state.source);
      return;
    }

    final queue = List<rust.UiTrack>.of(state.queue);
    final insertAt = (state.currentIndex + 1).clamp(0, queue.length);
    queue.insertAll(insertAt, tracks);
    state = state.copyWith(queue: queue);
    unawaited(_saveQueue());
    _invalidateGaplessNext();
  }

  /// 从播放队列移除一项；只移除队列入口，不删除音乐文件。
  ///
  /// 删除当前播放项时自动播放移除后同一位置的下一首（末尾则回到开头）。
  void removeFromQueue(int index) {
    if (index < 0 || index >= state.queue.length) return;

    final queue = List<rust.UiTrack>.of(state.queue);
    final int oldCurrent = state.currentIndex;
    final bool removingCurrent = index == oldCurrent;
    queue.removeAt(index);

    if (queue.isEmpty) {
      _openGeneration++;
      _wantsPlayback = false;
      _cancelGaplessPreparation();
      _currentPlaybackToken = null;
      _mediaLoaded = false;
      _pendingPosition = Duration.zero;
      _shuffleVisited.clear();
      _sessionTracker.onTrackChanged(null);
      unawaited(_clearFadeEffects());
      unawaited(_backend.stop());
      state = state.copyWith(
        queue: const <rust.UiTrack>[],
        currentIndex: 0,
        isPlaying: false,
        isPreview: false,
        position: Duration.zero,
        bufferedPosition: Duration.zero,
        duration: Duration.zero,
        phase: PlaybackPhase.idle,
        audioParams: null,
        audioBitrate: null,
      );
      unawaited(_saveQueue());
      unawaited(_saveState());
      return;
    }

    if (removingCurrent) {
      final int nextIndex = index % queue.length;
      state = state.copyWith(queue: queue, currentIndex: nextIndex);
      _shuffleVisited.clear();
      if (state.shuffle) _resetShuffleHistory(nextIndex);
      _openAndPlay(nextIndex, state.source);
      unawaited(_saveQueue());
      return;
    }

    final int nextIndex = index < oldCurrent ? oldCurrent - 1 : oldCurrent;
    state = state.copyWith(queue: queue, currentIndex: nextIndex);
    _shuffleVisited.clear();
    if (state.shuffle) _resetShuffleHistory(nextIndex);
    unawaited(_saveQueue());
    unawaited(_saveState());
    _invalidateGaplessNext();
  }

  /// 将队列项移动到当前曲目之后，作为下一首播放。
  void moveToNextInQueue(int index) {
    if (index < 0 || index >= state.queue.length) return;
    if (index == state.currentIndex) return;

    final queue = List<rust.UiTrack>.of(state.queue);
    final track = queue.removeAt(index);
    int nextCurrent = state.currentIndex;
    if (index < nextCurrent) nextCurrent -= 1;
    final insertAt = (nextCurrent + 1).clamp(0, queue.length);
    queue.insert(insertAt, track);

    state = state.copyWith(queue: queue, currentIndex: nextCurrent);
    _shuffleVisited.clear();
    if (state.shuffle) _resetShuffleHistory(nextCurrent);
    unawaited(_saveQueue());
    unawaited(_saveState());
    _invalidateGaplessNext();
  }

  /// 拖动排序队列；索引遵循 Flutter ReorderableListView 的语义。
  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= state.queue.length) return;
    if (newIndex == oldIndex) return;

    final queue = List<rust.UiTrack>.of(state.queue);
    final track = queue.removeAt(oldIndex);
    queue.insert(newIndex, track);

    int nextCurrent = state.currentIndex;
    if (oldIndex == nextCurrent) {
      nextCurrent = newIndex;
    } else if (oldIndex < nextCurrent && newIndex >= nextCurrent) {
      nextCurrent -= 1;
    } else if (oldIndex > nextCurrent && newIndex <= nextCurrent) {
      nextCurrent += 1;
    }

    final currentTrack = state.current;
    state = state.copyWith(queue: queue, currentIndex: nextCurrent);
    _shuffleVisited.clear();
    if (state.shuffle) _resetShuffleHistory(nextCurrent);
    // 防御性检查：当前曲目身份必须保持不变。
    assert(
      identical(state.current, currentTrack) || state.current == currentTrack,
    );
    unawaited(_saveQueue());
    unawaited(_saveState());
    _invalidateGaplessNext();
  }

  //以给定曲目为队列顺序播放(重置随机模式)
  void playSequential(List<rust.UiTrack> tracks, {String? source}) {
    if (tracks.isEmpty) return;
    load(tracks, 0, source: source, shuffle: false);
  }

  //以给定曲目为队列随机播放:随机起点,之后 next/播完都随机选曲
  void playShuffled(List<rust.UiTrack> tracks, {String? source}) {
    if (tracks.isEmpty) return;
    load(tracks, _random.nextInt(tracks.length), source: source, shuffle: true);
  }

  void _openAndPlay(int idx, String source) {
    final track = state.queue[idx];
    state = state.copyWith(
      currentIndex: idx,
      isPlaying: true,
      isPreview: false,
      position: Duration.zero,
      duration: _durationOf(track),
      source: source,
      // 同上:换曲时清掉旧曲的音频参数/码率
      audioParams: null,
      audioBitrate: null,
      errorMessage: null,
    );
    // 手动选曲也计入本次随机轮次,避免自动切歌时重复选中
    if (state.shuffle) _shuffleVisited.add(idx);
    _mediaLoaded = true;
    _pendingPosition = Duration.zero;
    _currentNeteaseScrobbleEligible = false;
    _currentPlaybackOrigin = null;
    _engineRetryTrackKey = null;
    _sessionTracker.onTrackChanged(track);
    unawaited(_openResolved(track));
    unawaited(_saveState());
  }

  /// 异步解析播放源(本地文件或远端 stream URL)后打开。
  /// 用 generation 防止快速切歌时旧请求覆盖新曲目。
  Future<void> _openResolved(rust.UiTrack track, {int attempt = 0}) async {
    final generation = ++_openGeneration;
    _cancelGaplessPreparation();
    final previousToken = _currentPlaybackToken;
    _currentPlaybackToken = null;
    final gaplessController = _gaplessController;
    if (gaplessController != null && previousToken != null) {
      unawaited(_clearGaplessNext(gaplessController, previousToken));
    }
    _fadeOutTrackGeneration = null;
    final fadeCommandGeneration = ++_fadeCommandGeneration;
    _wantsPlayback = true;
    _preparingPlayback = true;
    _mediaLoaded = false;
    if (!state.isPlaying) {
      state = state.copyWith(isPlaying: true);
    }
    try {
      // 远端要先解析 stream URL;期间暂停旧音频,避免旧曲继续出声
      if (track.source == 'opensubsonic' ||
          track.source == 'lx' ||
          track.source == 'netease' ||
          track.source == 'qq') {
        await _backend.pause();
        if (generation != _openGeneration) return;
      }

      final playbackTrack = await _resolveTrack(track, refreshLx: attempt > 0);
      if (generation != _openGeneration) return;
      if (!_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        _mediaLoaded = false;
        return;
      }
      await _backend.pause();
      if (generation != _openGeneration) return;
      if (!_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        _mediaLoaded = false;
        return;
      }
      _currentNeteaseScrobbleEligible = playbackTrack.isNeteaseScrobbleEligible;
      _currentPlaybackOrigin = playbackTrack.playbackOrigin;
      _sessionTracker.setNeteaseScrobbleEligible(
        _currentNeteaseScrobbleEligible,
      );
      _sessionTracker.setPlaybackOrigin(_currentPlaybackOrigin);
      await _prepareFadeForOpen(withFadeIn: true);
      if (!_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        _mediaLoaded = false;
        return;
      }
      final currentToken = 'c${++_gaplessTokenSeq}';
      await _backend.open(
        playbackTrack.copyWith(token: currentToken),
        play: false,
      );
      if (generation != _openGeneration) return;
      _currentPlaybackToken = currentToken;
      _mediaLoaded = true;
      if (!_isCurrentPlaybackIntent(fadeCommandGeneration)) {
        await _backend.pause();
        return;
      }
      state = state.copyWith(
        isPreview: playbackTrack.isPreview,
        errorMessage: null,
      );
      _autoSkipCount = 0;
      _reportNowPlaying(track);
      _scheduleGaplessPrepare();
      await _playAfterOpen(fadeCommandGeneration);
    } catch (e) {
      if (generation != _openGeneration) return;
      if (attempt < _maxPlaybackRetries && _isRetryablePlaybackError(e)) {
        final delay = Duration(milliseconds: 500 * (1 << attempt));
        debugPrint(
          '打开曲目失败，${delay.inMilliseconds}ms 后重试 '
          '(${attempt + 1}/$_maxPlaybackRetries) source=${track.source} '
          'id=${track.id}: $e',
        );
        if (track.source == 'lx') _invalidateLxUrl(track);
        await Future<void>.delayed(delay);
        if (generation != _openGeneration) return;
        return _openResolved(track, attempt: attempt + 1);
      }
      await _handlePlaybackFailure(track, e);
    } finally {
      if (generation == _openGeneration) {
        _preparingPlayback = false;
      }
    }
  }

  bool _isRetryablePlaybackError(Object error) {
    final text = error.toString();
    if (text.contains('需要登录')) return false;
    if (text.contains('未启用') ||
        text.contains('未导入') ||
        text.contains('no enabled source')) {
      return false;
    }
    return true;
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(errorMessage: null);
  }

  /// Retry the current track, bypassing a possibly stale LX URL.
  Future<void> retryCurrent() async {
    final track = state.current;
    if (track == null) return;
    clearError();
    _autoSkipCount = 0;
    _engineRetryTrackKey = null;
    if (track.source == 'lx') _invalidateLxUrl(track);
    await _openResolved(track);
  }

  String _playbackErrorMessage(Object error) {
    final raw = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    final message = raw.length > 320 ? '${raw.substring(0, 320)}…' : raw;
    return message.isEmpty ? '播放失败' : '播放失败：$message';
  }

  FadeSettings get _fadeSettings => ref.read(fadeSettingsProvider);

  FadeEffectsController? get _fadeEffectsController {
    final backend = _backend;
    return backend is FadeEffectsController
        ? backend as FadeEffectsController
        : null;
  }

  GaplessPlaybackController? get _gaplessController {
    final backend = _backend;
    return backend is GaplessPlaybackController
        ? backend as GaplessPlaybackController
        : null;
  }

  void _onGaplessSettingChanged(bool enabled) {
    _gaplessEnabled = enabled;
    if (!enabled) {
      _cancelGaplessPreparation();
      final controller = _gaplessController;
      final token = _currentPlaybackToken;
      if (controller != null && token != null) {
        unawaited(_clearGaplessNext(controller, token));
      }
      return;
    }
    _scheduleGaplessPrepare();
  }

  void _cancelGaplessPreparation() {
    _gaplessPrepSeq++;
    _preparedGaplessNext = null;
  }

  Future<void> _clearGaplessNext(
    GaplessPlaybackController controller,
    String afterToken,
  ) async {
    try {
      await controller.setNextTrack(null, afterToken: afterToken);
    } catch (error) {
      debugPrint('清空下一首预装载失败: $error');
    }
  }

  void _scheduleGaplessPrepare() {
    if (!_gaplessEnabled || !_mediaLoaded || _currentPlaybackToken == null) {
      _gaplessPrepSeq++;
      _preparedGaplessNext = null;
      return;
    }
    final seq = ++_gaplessPrepSeq;
    unawaited(
      _prepareGaplessNext(seq).catchError((Object error, StackTrace _) {
        debugPrint('准备无缝播放下一首失败: $error');
      }),
    );
  }

  /// 队列/循环/随机变化时，先立刻撤销旧的预装载，避免旧 token 的曲目被
  /// mpv 抢先自动切换到（新队列已不需要它）。
  void _invalidateGaplessNext() {
    _cancelGaplessPreparation();
    if (!_gaplessEnabled || !_mediaLoaded || _currentPlaybackToken == null) {
      return;
    }
    final controller = _gaplessController;
    final token = _currentPlaybackToken;
    if (controller != null && token != null) {
      unawaited(_clearGaplessNext(controller, token));
    }
    _scheduleGaplessPrepare();
  }

  ({int index, bool startsNewRound})? _selectGaplessNext() {
    final length = state.queue.length;
    if (length == 0 || state.repeatMode == PlaybackRepeatMode.single) {
      return null;
    }
    final current = state.currentIndex;
    if (state.shuffle && length > 1) {
      final remaining = <int>[
        for (var i = 0; i < length; i++)
          if (i != current && !_shuffleVisited.contains(i)) i,
      ];
      if (remaining.isNotEmpty) {
        return (
          index: remaining[_random.nextInt(remaining.length)],
          startsNewRound: false,
        );
      }
      if (state.repeatMode == PlaybackRepeatMode.all) {
        final candidates = <int>[
          for (var i = 0; i < length; i++)
            if (i != current) i,
        ];
        if (candidates.isNotEmpty) {
          return (
            index: candidates[_random.nextInt(candidates.length)],
            startsNewRound: true,
          );
        }
      }
      return null;
    }
    if (current < length - 1) {
      return (index: current + 1, startsNewRound: false);
    }
    if (state.repeatMode == PlaybackRepeatMode.all) {
      return (index: 0, startsNewRound: false);
    }
    return null;
  }

  Future<void> _prepareGaplessNext(int seq) async {
    final controller = _gaplessController;
    if (controller == null) return;
    final currentToken = _currentPlaybackToken;
    if (!_gaplessEnabled ||
        !_mediaLoaded ||
        currentToken == null ||
        state.queue.isEmpty ||
        state.repeatMode == PlaybackRepeatMode.single) {
      _preparedGaplessNext = null;
      if (currentToken != null) {
        await _clearGaplessNext(controller, currentToken);
      }
      return;
    }

    final selection = _selectGaplessNext();
    if (selection == null) {
      _preparedGaplessNext = null;
      await _clearGaplessNext(controller, currentToken);
      return;
    }

    final generation = _openGeneration;
    final nextIndex = selection.index;
    final track = state.queue[nextIndex];
    final token = 'g${++_gaplessTokenSeq}';
    final pending = _PreparedGaplessNext(
      token: token,
      queueIndex: nextIndex,
      uiTrack: track,
      generation: generation,
      startsNewShuffleRound: selection.startsNewRound,
    );
    _preparedGaplessNext = pending;
    try {
      final resolved = await _resolveTrack(track);
      if (seq != _gaplessPrepSeq || generation != _openGeneration) return;
      final prepared = pending.withPlaybackTrack(
        resolved.copyWith(token: token),
      );
      _preparedGaplessNext = prepared;
      await controller.setNextTrack(
        prepared.playbackTrack,
        afterToken: currentToken,
      );
    } catch (error) {
      debugPrint('预解析下一首失败: $error');
      if (seq == _gaplessPrepSeq && _preparedGaplessNext?.token == token) {
        _preparedGaplessNext = null;
        await _clearGaplessNext(controller, currentToken);
      }
    }
  }

  void _onGaplessAutoAdvanced(String token) {
    final prepared = _preparedGaplessNext;
    if (prepared == null || prepared.token != token) return;
    if (prepared.generation != _openGeneration) return;
    final playbackTrack = prepared.playbackTrack;
    if (playbackTrack == null) return;

    final queue = state.queue;
    final index = prepared.queueIndex;
    if (index < 0 || index >= queue.length) return;
    final track = queue[index];
    if (track.id != prepared.uiTrack.id) return;

    final previousIndex = state.currentIndex;
    _openGeneration++;
    _gaplessPrepSeq++;
    _currentPlaybackToken = prepared.token;
    _preparedGaplessNext = null;
    _autoSkipCount = 0;
    _engineRetryTrackKey = null;
    _resetFadeForTrackSwitch();
    if (state.shuffle) {
      if (prepared.startsNewShuffleRound) {
        _shuffleVisited.clear();
        _shuffleVisited.add(previousIndex);
      }
      _shuffleVisited.add(index);
    }

    _currentNeteaseScrobbleEligible = playbackTrack.isNeteaseScrobbleEligible;
    _currentPlaybackOrigin = playbackTrack.playbackOrigin;
    _sessionTracker.onCompleted();
    _sessionTracker.onTrackChanged(track);
    _sessionTracker.onPlaying(true);
    _sessionTracker.setNeteaseScrobbleEligible(_currentNeteaseScrobbleEligible);
    _sessionTracker.setPlaybackOrigin(_currentPlaybackOrigin);
    state = state.copyWith(
      currentIndex: index,
      isPlaying: true,
      isPreview: playbackTrack.isPreview,
      position: Duration.zero,
      duration: _durationOf(track),
      bufferedPosition: Duration.zero,
      audioParams: null,
      audioBitrate: null,
      errorMessage: null,
    );
    _reportNowPlaying(track);
    _scheduleGaplessPrepare();
    unawaited(_saveState());
  }

  Duration _fadeDurationFromSeconds(double seconds) {
    final clamped = seconds.clamp(0.0, kFadeMaxSeconds).toDouble();
    return Duration(milliseconds: (clamped * 1000).round());
  }

  Future<void> _pushFadeEffects() async {
    final controller = _fadeEffectsController;
    if (controller == null) return;
    try {
      await controller.configureFade(
        fadeIn: _fadeInDuration,
        fadeOutStart: _fadeOutStart,
        fadeOutDuration: _fadeOutDuration,
      );
    } catch (error) {
      debugPrint('应用淡入淡出效果失败: $error');
    }
  }

  /// 打开曲目前的滤镜链配置：清掉上一首的淡出，并按需启用淡入。
  Future<void> _prepareFadeForOpen({required bool withFadeIn}) async {
    final fade = _fadeSettings;
    _fadeInDuration = withFadeIn && fade.enabled
        ? _fadeDurationFromSeconds(fade.fadeInSeconds)
        : Duration.zero;
    _fadeOutStart = null;
    _fadeOutDuration = null;
    _fadeOutTrackGeneration = null;
    await _pushFadeEffects();
  }

  Future<void> _clearFadeEffects() async {
    _fadeInDuration = Duration.zero;
    _fadeOutStart = null;
    _fadeOutDuration = null;
    _fadeOutTrackGeneration = null;
    await _pushFadeEffects();
  }

  /// 无缝推进到下一首时：保留淡入，清掉上一首的淡出。
  void _resetFadeForTrackSwitch() {
    final fade = _fadeSettings;
    _fadeInDuration = fade.enabled
        ? _fadeDurationFromSeconds(fade.fadeInSeconds)
        : Duration.zero;
    _fadeOutStart = null;
    _fadeOutDuration = null;
    _fadeOutTrackGeneration = null;
    unawaited(_pushFadeEffects());
  }

  void _onFadeSettingsChanged(FadeSettings fade) {
    if (!_mediaLoaded) return;
    _fadeInDuration = fade.enabled
        ? _fadeDurationFromSeconds(fade.fadeInSeconds)
        : Duration.zero;
    _fadeOutStart = null;
    _fadeOutDuration = null;
    _fadeOutTrackGeneration = null;
    unawaited(_pushFadeEffects());
    _maybeFadeOutAtTrackEnd(state.position, state.duration);
  }

  Future<void> _playAfterOpen(int commandGeneration) async {
    if (!_isCurrentPlaybackIntent(commandGeneration)) return;
    await _backend.play();
    if (!_isCurrentPlaybackIntent(commandGeneration) && !_wantsPlayback) {
      await _backend.pause();
    }
  }

  Future<void> _playImmediately() async {
    final commandGeneration = ++_fadeCommandGeneration;
    _wantsPlayback = true;
    _fadeOutTrackGeneration = null;
    if (!_isCurrentPlaybackIntent(commandGeneration)) return;
    await _backend.play();
  }

  Future<void> _pauseImmediately() async {
    ++_fadeCommandGeneration;
    _wantsPlayback = false;
    _fadeOutTrackGeneration = null;
    _backend.onPauseRequested();
    // 解析/装载尚未完成时引擎不会发出 playing=false，需要立即同步状态并
    // 取消本次装载；否则按钮会一直停留在暂停态且再次点击无效。
    if (_preparingPlayback || _loadingMedia) {
      ++_openGeneration;
      _preparingPlayback = false;
      _loadingMedia = false;
    }
    if (state.isPlaying) {
      state = state.copyWith(isPlaying: false);
    }
    await _backend.pause();
  }

  void _maybeFadeOutAtTrackEnd(Duration position, Duration duration) {
    if (!_mediaLoaded || !state.isPlaying || duration <= Duration.zero) return;
    if (_fadeOutDuration != null) return;
    final fade = _fadeSettings;
    if (!fade.enabled || fade.fadeOutSeconds <= 0) return;
    final fadeOut = _fadeDurationFromSeconds(fade.fadeOutSeconds);
    if (fadeOut <= Duration.zero) return;

    final remaining = duration - position;
    if (remaining > fadeOut) return;
    if (_fadeOutTrackGeneration == _openGeneration) return;

    _fadeOutTrackGeneration = _openGeneration;
    _fadeOutDuration = fadeOut;
    _fadeOutStart = duration > fadeOut ? duration - fadeOut : Duration.zero;
    unawaited(_pushFadeEffects());
  }

  bool _isCurrentPlaybackIntent(int commandGeneration) =>
      commandGeneration == _fadeCommandGeneration && _wantsPlayback;

  String _lxUrlCacheKey(rust.UiTrack track, String quality) {
    return '${track.sourceId}\u0000${track.id}\u0000$quality';
  }

  String? _cachedLxUrl(rust.UiTrack track, String quality) {
    final key = _lxUrlCacheKey(track, quality);
    final entry = _lxUrlCache[key];
    if (entry == null) return null;
    if (DateTime.now().isAfter(entry.expiresAt)) {
      _lxUrlCache.remove(key);
      return null;
    }
    return entry.url;
  }

  void _cacheLxUrl(rust.UiTrack track, String quality, String url) {
    _lxUrlCache[_lxUrlCacheKey(track, quality)] = _LxUrlCacheEntry(
      url,
      DateTime.now().add(_lxUrlTtl),
    );
  }

  void _invalidateLxUrl(rust.UiTrack track) {
    final prefix = '${track.sourceId}\u0000${track.id}\u0000';
    _lxUrlCache.removeWhere((key, _) => key.startsWith(prefix));
  }

  /// 本地曲目走 file://,远端曲目走 OpenSubsonic/LX 解析出的 stream URL。
  Future<PlaybackTrack> _resolveTrack(
    rust.UiTrack t, {
    bool refreshLx = false,
  }) async {
    if (t.source == 'netease' || t.source == 'qq') {
      var baseUrl = ref.read(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        // 应用刚启动或 sidecar 正在重启时，等待就绪再解析直链。
        await ref.read(modeHostProvider.notifier).waitUntilReady();
        baseUrl = ref.read(onlineBaseUrlProvider);
      }
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.read(onlineTokenProvider.future);
      final quality = ref.read(onlineDefaultQualityProvider);
      final allowLxFallback = ref.read(onlineAllowLxFallbackProvider);
      late final rust_online.UiOnlineResolvedAudio resolved;
      try {
        resolved = await rust_online.onlineResolveAudio(
          baseUrl: baseUrl,
          token: token,
          source: t.source,
          trackId: onlinePlatformId(t),
          quality: quality,
        );
      } catch (error) {
        debugPrint(
          '在线音源直链解析失败 source=${t.source} id=${onlinePlatformId(t)} '
          'error=$error',
        );
        if (error.toString().contains('需要登录')) rethrow;
        if (allowLxFallback) {
          final fallback = await _resolveOnlineLxFallback(t);
          if (fallback != null) return fallback;
        }
        rethrow;
      }
      if (resolved.isPreview && allowLxFallback) {
        final fallback = await _resolveOnlineLxFallback(t);
        if (fallback != null) return fallback;
        throw StateError('网易云返回试听音源，但洛雪后备未能解析完整音源');
      }
      return PlaybackTrack(
        uri: resolved.url,
        headers: _onlineHeaders(t.source),
        fallbackDuration: _durationOf(t),
        isPreview: resolved.isPreview,
        isNeteaseScrobbleEligible: t.source == 'netease' && !resolved.isPreview,
        playbackOrigin: t.source == 'netease'
            ? (resolved.isPreview ? 'netease_preview' : 'netease_native')
            : null,
        enforceHttps: true,
      );
    }
    if (t.source == 'lx' && t.sourceId.isNotEmpty) {
      final music = lxMusicInfoFromTrack(t);
      final preferred = ref.read(lxDefaultQualityProvider);
      final available = lxAvailableQualities(t.sourceExtraJson);
      // 有音质清单时只尝试真实存在的档位（从高到低），省掉注定失败的请求；
      // 没有清单（老数据/平台未提供）则回退到「默认音质 + 元数据推断 + 128k」。
      final qualities = <String>{};
      if (available.isNotEmpty) {
        if (available.contains(preferred)) qualities.add(preferred);
        qualities.addAll(available);
      } else {
        qualities
          ..add(preferred)
          ..add(lxQualityForTrack(t));
      }
      qualities.add('128k');
      final qualityLadder = qualities.toList(growable: false);
      final totalWatch = Stopwatch()..start();
      Object? lastError;
      debugPrint(
        'LX play resolve start source=${t.sourceId} songmid=${t.id} '
        'qualities=$qualityLadder',
      );
      for (final quality in qualityLadder) {
        if (!refreshLx) {
          final cached = _cachedLxUrl(t, quality);
          if (cached != null) {
            debugPrint('LX play cache hit quality=$quality');
            return PlaybackTrack(
              uri: cached,
              fallbackDuration: _durationOf(t),
              enforceHttps: true,
            );
          }
        }
        final attemptWatch = Stopwatch()..start();
        try {
          debugPrint('LX play attempt start quality=$quality');
          final url = await rust_lx.resolveLxMusicUrl(
            source: t.sourceId,
            music: music,
            quality: quality,
          );
          _cacheLxUrl(t, quality, url);
          debugPrint(
            'LX play attempt ok quality=$quality '
            'elapsed=${attemptWatch.elapsedMilliseconds}ms',
          );
          debugPrint(
            'LX play resolve done source=${t.sourceId} songmid=${t.id} '
            'total=${totalWatch.elapsedMilliseconds}ms',
          );
          return PlaybackTrack(
            uri: url,
            fallbackDuration: _durationOf(t),
            enforceHttps: true,
          );
        } catch (error) {
          lastError = error;
          debugPrint(
            'LX play attempt failed quality=$quality '
            'elapsed=${attemptWatch.elapsedMilliseconds}ms error=$error',
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      }
      debugPrint(
        'LX play resolve failed source=${t.sourceId} songmid=${t.id} '
        'total=${totalWatch.elapsedMilliseconds}ms',
      );
      throw lastError ?? StateError('LX 解析失败');
    }
    if (t.source == 'opensubsonic' && t.sourceId.isNotEmpty) {
      String url;
      try {
        url = await rust_subsonic.subsonicStreamUrl(
          sourceId: t.sourceId,
          trackId: t.id,
        );
      } catch (_) {
        // 启动重连可能还没完成,按需配置后重试一次
        await ensureSubsonicConfigured(ref, t.sourceId);
        url = await rust_subsonic.subsonicStreamUrl(
          sourceId: t.sourceId,
          trackId: t.id,
        );
      }
      return PlaybackTrack(uri: url, fallbackDuration: _durationOf(t));
    }
    final uri = t.path.isEmpty
        ? t.id
        : t.path.startsWith('content://')
        ? t.path
        : Uri.file(t.path).toString();
    return PlaybackTrack(uri: uri, fallbackDuration: _durationOf(t));
  }

  Map<String, String> _onlineHeaders(String source) {
    const userAgent =
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36';
    return switch (source) {
      'netease' => <String, String>{
        'Referer': 'https://music.163.com/',
        'User-Agent': userAgent,
      },
      'qq' => <String, String>{
        'Referer': 'https://y.qq.com/',
        'User-Agent': userAgent,
      },
      _ => const <String, String>{},
    };
  }

  /// 在线音源无版权/试听时，尝试对应平台的洛雪解析。
  Future<PlaybackTrack?> _resolveOnlineLxFallback(rust.UiTrack track) async {
    final platform = onlineLxPlatform(track.source);
    if (platform == null) return null;
    // 首次启动时洛雪可能需要十几秒加载脚本，不能过早把后备音源判为不可用。
    final ready = await ref
        .read(lxRuntimeProvider.notifier)
        .ensurePlayable(platform)
        .timeout(const Duration(seconds: 60), onTimeout: () => false);
    if (!ready) {
      debugPrint('在线 LX fallback: $platform 不可用');
      return null;
    }

    final singers = track.artist
        .split('、')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    final music = rust_lx.UiLxMusicInfo(
      source: platform,
      id: onlinePlatformId(track),
      name: track.title,
      singer: singers,
      album: track.album,
      albumId: track.albumId,
      interval: track.durationSeconds.toInt(),
      img: track.coverId,
      extraJson: track.sourceExtraJson,
    );
    final onlineQuality = ref.read(onlineDefaultQualityProvider);
    final qualities = lxOnlineFallbackQualities(onlineQuality);
    for (final quality in qualities) {
      try {
        final url = await rust_lx.resolveLxMusicUrl(
          source: platform,
          music: music,
          quality: quality,
        );
        if (url.isEmpty) continue;
        debugPrint('在线 LX fallback 成功 source=$platform quality=$quality');
        return PlaybackTrack(
          uri: url,
          fallbackDuration: _durationOf(track),
          playbackOrigin: track.source == 'netease'
              ? 'netease_lx_fallback'
              : null,
          enforceHttps: true,
        );
      } catch (error) {
        debugPrint('在线 LX fallback 失败 quality=$quality: $error');
      }
    }
    return null;
  }

  //从解析的'03:24'时长文本转成 Duration,失败则用整曲默认值
  static Duration _durationOf(rust.UiTrack t) {
    final parts = t.duration.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]);
      final s = int.tryParse(parts[1]);
      if (m != null && s != null) return Duration(minutes: m, seconds: s);
    }
    return const Duration(seconds: 0);
  }

  //拖拽进度条定位:只改位置并同步给真实引擎 seek,不改变播放状态。
  //isPlaying 完全由引擎的 playingStream 驱动,避免"暂停时拖条被误判为播放"导致按钮状态失真。
  void seek(Duration position) {
    final total = state.duration.inMilliseconds;
    final ms = position.inMilliseconds.clamp(0, total > 0 ? total : 0);
    final target = Duration(milliseconds: ms);
    state = state.copyWith(position: target);
    _sessionTracker.onSeek(target);
    if (_fadeOutDuration != null &&
        (_fadeOutStart == null || target < _fadeOutStart!)) {
      _fadeOutTrackGeneration = null;
      _fadeOutStart = null;
      _fadeOutDuration = null;
      unawaited(_pushFadeEffects());
    } else if (state.isPlaying) {
      _maybeFadeOutAtTrackEnd(target, state.duration);
    }

    if (!_mediaLoaded) {
      // 引擎尚未装载:只记录首次播放时的起播位置
      _pendingPosition = target;
      return;
    }
    _backend.seek(target);
  }

  //手动"下一首":随机模式下随机选曲(避开当前曲),否则顺序下一首并首尾循环。
  //手动切歌不受 repeatMode 影响,始终有下一首。
  void next() {
    if (state.queue.isEmpty) return;
    if (state.shuffle && state.queue.length > 1) {
      final idx = _nextShuffleIndex(manual: true);
      if (idx != null) play(idx);
      return;
    }
    play(state.currentIndex + 1);
  }

  //单曲播放完成:按 repeatMode 决定重播当前曲 / 下一首 / 停在末尾
  void _onCompleted() {
    if (state.queue.isEmpty) return;
    // 先结算本次播放(完成态),后面若继续切歌会重新开会话
    _sessionTracker.onCompleted();

    // 单曲循环:原位从头重播,不重新装载文件
    if (state.repeatMode == PlaybackRepeatMode.single) {
      _replayCurrent();
      return;
    }

    // 试听片段结束后仍然按队列继续；只有队列确实没有下一首时才停在末尾。
    // 这样预览曲目不会阻塞整个队列的连续播放。
    if (state.isPreview) {
      debugPrint('试听片段结束，按当前队列继续');
    }

    // 随机模式:优先选本轮未播放过的曲目;本轮听完且非列表循环时停在末尾
    if (state.shuffle && state.queue.length > 1) {
      final idx = _nextShuffleIndex(manual: false);
      if (idx != null) {
        play(idx);
      } else {
        // 本轮随机已经播完，引擎已停止，状态也必须是暂停。
        state = state.copyWith(position: state.duration, isPlaying: false);
      }
      return;
    }

    // 顺序模式:还没到最后一首就继续往后
    if (state.currentIndex < state.queue.length - 1) {
      play(state.currentIndex + 1);
      return;
    }

    // 已到最后一首:列表循环回到开头;off 则停在末尾(引擎已停止)
    if (state.repeatMode == PlaybackRepeatMode.all) {
      play(0);
      return;
    }
    state = state.copyWith(position: state.duration, isPlaying: false);
  }

  /// 随机播放选曲:优先选本轮未播放过的曲目,保证 off 模式下每首只播一次。
  /// 本轮听完后:列表循环或手动切歌会开启新一轮;顺序播完返回 null(停在末尾)。
  int? _nextShuffleIndex({required bool manual}) {
    final length = state.queue.length;
    final current = state.currentIndex;

    final remaining = <int>[
      for (var i = 0; i < length; i++)
        if (i != current && !_shuffleVisited.contains(i)) i,
    ];
    if (remaining.isNotEmpty) {
      final idx = remaining[_random.nextInt(remaining.length)];
      _shuffleVisited.add(idx);
      return idx;
    }

    // 本轮已听完:列表循环或手动切歌开启新一轮
    if (state.repeatMode == PlaybackRepeatMode.all || manual) {
      final candidates = <int>[
        for (var i = 0; i < length; i++)
          if (i != current) i,
      ];
      if (candidates.isEmpty) return null;
      _shuffleVisited
        ..clear()
        ..add(current);
      final idx = candidates[_random.nextInt(candidates.length)];
      _shuffleVisited.add(idx);
      return idx;
    }
    return null;
  }

  /// 重置随机轮次,把当前曲目标记为已播放
  void _resetShuffleHistory(int current) {
    _shuffleVisited
      ..clear()
      ..add(current);
  }

  //单曲循环:seek 回 0 再播,避免重新 open 整个文件
  void _replayCurrent() {
    _sessionTracker.onTrackChanged(state.current);
    _sessionTracker.setNeteaseScrobbleEligible(_currentNeteaseScrobbleEligible);
    _sessionTracker.setPlaybackOrigin(_currentPlaybackOrigin);
    state = state.copyWith(position: Duration.zero, isPlaying: true);
    final fade = _fadeSettings;
    _fadeInDuration = fade.enabled
        ? _fadeDurationFromSeconds(fade.fadeInSeconds)
        : Duration.zero;
    _fadeOutStart = null;
    _fadeOutDuration = null;
    _fadeOutTrackGeneration = null;
    unawaited(_pushFadeEffects());
    _backend.seek(Duration.zero);
    unawaited(_playImmediately());
    _reportNowPlaying(state.current);
  }

  //上一首
  void prev() => play(state.currentIndex - 1);

  //随机播放开关
  void toggleShuffle() {
    final enabled = !state.shuffle;
    state = state.copyWith(shuffle: enabled);
    if (enabled) {
      _resetShuffleHistory(state.currentIndex);
    } else {
      _shuffleVisited.clear();
    }
    unawaited(_saveState());
    _invalidateGaplessNext();
  }

  //重复模式轮换: 顺序 -> 单曲 -> 列表 -> 顺序
  void cycleRepeat() {
    final next = switch (state.repeatMode) {
      PlaybackRepeatMode.off => PlaybackRepeatMode.single,
      PlaybackRepeatMode.single => PlaybackRepeatMode.all,
      PlaybackRepeatMode.all => PlaybackRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
    unawaited(_saveState());
    _invalidateGaplessNext();
  }

  /// 从持久化的 name 还原重复模式
  static PlaybackRepeatMode _repeatModeFromName(String name) {
    return PlaybackRepeatMode.values.firstWhere(
      (mode) => mode.name == name,
      orElse: () => PlaybackRepeatMode.off,
    );
  }

  /// 只写小状态文件(索引/当前曲 id/来源/模式),不记录播放进度
  Future<void> _saveState() async {
    if (state.queue.isEmpty) return;
    if (_savingState) {
      _stateSavePending = true;
      return;
    }
    final current = state.current;
    final snapshot = PlaybackStateSnapshot(
      currentIndex: state.currentIndex,
      currentTrackId: current?.id,
      source: state.source,
      shuffle: state.shuffle,
      repeatMode: state.repeatMode.name,
    );
    _savingState = true;
    try {
      await ref.read(playbackSnapshotStoreProvider).saveState(snapshot);
    } finally {
      _savingState = false;
      // 写入期间状态又变了:补写一次最新状态
      if (_stateSavePending) {
        _stateSavePending = false;
        unawaited(_saveState());
      }
    }
  }

  /// 队列文件可能较大,只在队列内容变化时写
  Future<void> _saveQueue() async {
    if (state.queue.isEmpty) return;
    if (_savingQueue) {
      _queueSavePending = true;
      return;
    }
    final queue = state.queue;
    final signature = _queueSignature(queue);
    if (signature == _lastSavedQueueSignature) return;

    _savingQueue = true;
    try {
      await ref.read(playbackSnapshotStoreProvider).saveQueue(queue);
      _lastSavedQueueSignature = signature;
    } finally {
      _savingQueue = false;
      // 写入期间队列又变了:补写最新队列
      if (_queueSavePending) {
        _queueSavePending = false;
        unawaited(_saveQueue());
      }
    }
  }

  /// 队列指纹:按曲目 id 顺序哈希。整库点歌时队列不变,可跳过重复写盘。
  static int _queueSignature(List<rust.UiTrack> queue) =>
      Object.hashAll(queue.map((t) => t.id));
}

//全局播放状态
final playerProvider = NotifierProvider<PlayerNotifier, PlayerState>(
  PlayerNotifier.new,
);
