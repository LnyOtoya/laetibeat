import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart' as mpv;

import 'playback_backend.dart';
import 'audio_effects.dart';
import 'online_audio_https_proxy.dart';

/// 全平台播放后端：mpv_audio_kit（libmpv + FFmpeg）。
///
/// 系统媒体会话由 `audio_service` 独占，因此这里**不调用**
/// `Player.setMediaSession`。音频焦点由 [AudioFocusService] 通过
/// `audio_session` 补齐。
class MpvAudioBackend
    implements
        PlaybackBackend,
        AudioEffectsController,
        FadeEffectsController,
        LoudnessController,
        SpatialEffectsController,
        MsebController,
        BassEnhancementController,
        DynamicsController,
        UserPauseSource,
        AudioDuckController,
        GaplessPlaybackController {
  MpvAudioBackend() {
    // 幂等：首次真正初始化原生 libmpv。
    mpv.MpvAudioKit.ensureInitialized();
    _player = mpv.Player(
      configuration: const mpv.PlayerConfiguration(
        autoPlay: false,
        // 音乐播放器语义：每次 open 都从头播，绝不静默续播。
        resumePlayback: false,
        // HTTP 直播流/无 Range 的音频也支持在已缓存范围内 seek。
        forceSeekable: true,
      ),
    );
    _playlistSubscription = _player.stream.playlist.listen(_onPlaylistChanged);
    unawaited(_applyAudioEffects());
    unawaited(_applyNetworkDefaults());
    unawaited(setGaplessEnabled(_gaplessEnabled));
  }

  /// 网络波动下的缓冲/断线重连默认值。
  /// mpv_audio_kit 自带 HTTP 断线重连（0/1/3/7s，最多 5 次），这里延长
  /// 最大重连间隔并扩大预读缓冲，减少弱网下的卡顿和直接切歌。
  Future<void> _applyNetworkDefaults() async {
    try {
      await _player.setNetworkTimeout(const Duration(seconds: 15));
      await _player.setCache(
        const mpv.CacheSettings(
          mode: mpv.Cache.auto,
          secs: Duration(minutes: 10),
          onDisk: false,
          pause: true,
          pauseWait: Duration(seconds: 1),
          pauseInitial: false,
        ),
      );
      await _player.setDemuxer(
        const mpv.DemuxerSettings(
          maxBytes: 64 * 1024 * 1024,
          maxBackBytes: 16 * 1024 * 1024,
          readahead: Duration(seconds: 5),
        ),
      );
      await _player.sendRawCommand(<String>[
        'change-list',
        'stream-lavf-o',
        'add',
        'reconnect_delay_max=30',
      ]);
    } catch (error) {
      debugPrint('应用网络缓冲设置失败: $error');
    }
  }

  static const List<double> _equalizerFrequencies = <double>[
    31,
    62,
    125,
    250,
    500,
    1000,
    2000,
    4000,
    8000,
    16000,
  ];

  late final mpv.Player _player;
  late final StreamSubscription<mpv.Playlist> _playlistSubscription;
  final OnlineAudioHttpsProxy _audioProxy = OnlineAudioHttpsProxy();
  final StreamController<void> _userPauseRequests =
      StreamController<void>.broadcast();
  final StreamController<String> _autoAdvancedTokens =
      StreamController<String>.broadcast();
  String? _activeProxyUrl;
  String? _queuedProxyUrl;
  String? _activeToken;
  String? _queuedToken;
  String? _lastPlaylistToken;
  double _volume = 1.0;
  double _duckFactor = 1.0;

  bool _gaplessEnabled = true;
  Future<void> _gaplessConfigTail = Future<void>.value();
  Future<void> _playlistOpTail = Future<void>.value();

  bool _equalizerEnabled = false;
  List<double> _equalizerGains = List<double>.filled(
    _equalizerFrequencies.length,
    0,
  );
  Duration _fadeInDuration = Duration.zero;
  Duration? _fadeOutStart;
  Duration? _fadeOutDuration;
  LoudnessMode _loudnessMode = LoudnessMode.off;
  double _loudnessPreampDb = 0;
  double _loudnessFallbackDb = 0;
  double _loudnessTargetLufs = -16;
  bool _stereoWidenEnabled = false;
  double _stereoWidenIntensity = 0.5;
  bool _surroundEnabled = false;
  double _surroundIntensity = 0.5;
  bool _ambienceEnabled = false;
  double _ambienceIntensity = 0.5;
  bool _msebEnabled = false;
  List<double> _msebValues = List<double>.filled(MsebBand.values.length, 0);
  bool _bassEnhancementEnabled = false;
  double _bassEnhancementIntensity = 0.5;
  bool _compressorEnabled = false;
  double _compressorThresholdDb = -24;
  double _compressorRatio = 2;
  bool _limiterEnabled = false;
  double _limiterCeilingDb = -1.5;
  Future<void> _loudnessConfigTail = Future<void>.value();
  Future<void> _effectWriteTail = Future<void>.value();

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream =>
      _player.stream.duration.where((d) => d > Duration.zero);

  /// `playWhenReady` 是播放/暂停意图；`playing` 只是实际出声状态，
  /// seek/缓冲期间会瞬抖，不能用于 UI、通知和 scrobble。
  @override
  Stream<bool> get playingStream => _player.stream.playWhenReady;

  @override
  Stream<void> get completedStream =>
      _player.stream.completed.where((done) => done).map((_) {});

  @override
  Stream<PlaybackPhase> get phaseStream =>
      _player.stream.playbackState.map(_mapPhase);

  @override
  Stream<Duration> get bufferedPositionStream => _player.stream.buffer;

  /// 只把真正的播放失败上报给上层。
  ///
  /// mpv 的 `error` 流同时包含 [mpv.LogError]（解码器/音频输出的
  /// 信息性错误，多数不影响继续播放）和 [mpv.EndFileError]（文件装载或
  /// 播放失败）。后者才是需要触发重试/切歌的事件。
  @override
  Stream<String> get errorStream => _player.stream.error
      .where((error) => error is mpv.EndFileError)
      .map((error) => error.message);

  @override
  Stream<AudioDeviceInfo> get audioDeviceStream => _player.stream.audioDevice
      .map((device) => AudioDeviceInfo(device.name, device.description));

  @override
  Stream<List<AudioDeviceInfo>> get audioDevicesStream =>
      _player.stream.audioDevices.map(
        (devices) => devices
            .map((device) => AudioDeviceInfo(device.name, device.description))
            .toList(growable: false),
      );

  @override
  Stream<AudioParamsInfo> get audioParamsStream =>
      _player.stream.audioParams.map((params) {
        final value = params.format?.mpvValue;
        return AudioParamsInfo(
          format: value == null || value == 'no' ? null : value,
          sampleRate: params.sampleRate,
          channelCount: params.channelCount,
        );
      });

  /// mpv 的 `audio-bitrate` 单位是 bps；上层接口与 UI 都按 Kbps 使用。
  @override
  Stream<double?> get audioBitrateStream => _player.stream.audioBitrate.map(
    (bitsPerSecond) => bitsPerSecond == null ? null : bitsPerSecond / 1000,
  );

  @override
  Future<void> setAudioDevice(String id) =>
      _player.setAudioDevice(mpv.Device(name: id, description: ''));

  @override
  Future<void> open(PlaybackTrack track, {bool play = true}) {
    return _enqueuePlaylistOp(() async {
      final proxyUrl = track.enforceHttps
          ? await _audioProxy.register(track.uri, headers: track.headers)
          : null;
      try {
        await _player.open(_mediaFor(track, proxyUrl: proxyUrl), play: play);
      } on Object {
        _audioProxy.release(proxyUrl);
        rethrow;
      }
      final previousProxyUrl = _activeProxyUrl;
      final previousQueuedProxyUrl = _queuedProxyUrl;
      _activeProxyUrl = proxyUrl;
      _queuedProxyUrl = null;
      _activeToken = track.token;
      _queuedToken = null;
      _lastPlaylistToken = track.token;
      _audioProxy.release(previousProxyUrl);
      _audioProxy.release(previousQueuedProxyUrl);

      // 滤波器链跨文件保留，但部分平台在首次 load 前写入会失败；
      // 装载成功后补一次，保证设置页的增益立即生效。
      unawaited(_applyAudioEffects());
    });
  }

  mpv.Media _mediaFor(PlaybackTrack track, {String? proxyUrl}) {
    final token = track.token;
    return mpv.Media(
      proxyUrl ?? track.uri,
      httpHeaders: proxyUrl == null && track.headers.isNotEmpty
          ? track.headers
          : null,
      extras: token == null ? null : <String, Object?>{_mediaTokenKey: token},
    );
  }

  static const String _mediaTokenKey = 'laetibeatToken';

  Future<void> _enqueuePlaylistOp(Future<void> Function() action) {
    final operation = _playlistOpTail.then((_) => action());
    _playlistOpTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<void> setGaplessEnabled(bool enabled) {
    _gaplessEnabled = enabled;
    final operation = _gaplessConfigTail.then((_) async {
      await _player.setGapless(enabled ? mpv.Gapless.weak : mpv.Gapless.no);
      await _player.setPrefetchPlaylist(enabled);
      if (!enabled) {
        await _enqueuePlaylistOp(_clearQueuedNext);
      }
    });
    _gaplessConfigTail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace _) {
        debugPrint('应用无缝播放设置失败: $error');
      },
    );
    return operation;
  }

  @override
  Stream<String> get autoAdvancedTokenStream => _autoAdvancedTokens.stream;

  @override
  Future<void> setNextTrack(
    PlaybackTrack? track, {
    required String afterToken,
  }) {
    return _enqueuePlaylistOp(() async {
      if (_activeToken != afterToken) return;
      if (!_gaplessEnabled || track == null) {
        await _clearQueuedNext();
        return;
      }
      final token = track.token;
      if (token == null || token.isEmpty || _queuedToken == token) return;

      final proxyUrl = track.enforceHttps
          ? await _audioProxy.register(track.uri, headers: track.headers)
          : null;
      if (_activeToken != afterToken) {
        _audioProxy.release(proxyUrl);
        return;
      }
      try {
        if (_queuedToken != null) {
          await _clearQueuedNext();
        }
        if (_activeToken != afterToken) {
          _audioProxy.release(proxyUrl);
          return;
        }
        await _player.add(_mediaFor(track, proxyUrl: proxyUrl));
      } on Object {
        _audioProxy.release(proxyUrl);
        rethrow;
      }
      _queuedToken = token;
      _queuedProxyUrl = proxyUrl;
    });
  }

  Future<void> _clearQueuedNext() async {
    if (_queuedToken == null) return;
    final proxyUrl = _queuedProxyUrl;
    _queuedToken = null;
    _queuedProxyUrl = null;
    try {
      await _player.clearPlaylist(keepCurrent: true);
    } finally {
      _audioProxy.release(proxyUrl);
    }
  }

  void _onPlaylistChanged(mpv.Playlist playlist) {
    final rawToken = playlist.current?.extras?[_mediaTokenKey];
    if (rawToken is! String || rawToken.isEmpty) return;
    if (rawToken == _lastPlaylistToken) return;
    _lastPlaylistToken = rawToken;
    if (rawToken == _queuedToken) {
      final previousActiveProxy = _activeProxyUrl;
      final nextProxy = _queuedProxyUrl;
      _queuedToken = null;
      _queuedProxyUrl = null;
      _activeToken = rawToken;
      _activeProxyUrl = nextProxy;
      _audioProxy.release(previousActiveProxy);

      // 清掉已经播完的历史条目，只保留当前曲目；排在应用下一次 add 之前。
      unawaited(
        _enqueuePlaylistOp(() async {
          try {
            await _player.clearPlaylist(keepCurrent: true);
          } catch (error) {
            debugPrint('清理无缝播放历史条目失败: $error');
          }
        }),
      );
      if (!_autoAdvancedTokens.isClosed) {
        _autoAdvancedTokens.add(rawToken);
      }
    } else {
      _activeToken = rawToken;
    }
  }

  @override
  Future<void> play() => _player.play();

  /// 用户主动暂停时通知焦点服务；系统打断造成的暂停不会走到这里。
  @override
  Stream<void> get userPauseRequests => _userPauseRequests.stream;

  @override
  void onPauseRequested() {
    if (!_userPauseRequests.isClosed) {
      _userPauseRequests.add(null);
    }
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  /// 上层音量是 0..1；mpv 的 `volume` 是 0..100（100 为 unity）。
  @override
  Future<void> setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
    return _applyVolume();
  }

  @override
  Future<void> setDuckFactor(double factor) {
    _duckFactor = factor.clamp(0.0, 1.0);
    return _applyVolume();
  }

  Future<void> _applyVolume() => _player.setVolume(_volume * _duckFactor * 100);

  @override
  Future<void> stop() {
    onPauseRequested();
    return _enqueuePlaylistOp(() async {
      try {
        await _player.stop();
      } finally {
        final activeProxy = _activeProxyUrl;
        final queuedProxy = _queuedProxyUrl;
        _activeProxyUrl = null;
        _queuedProxyUrl = null;
        _activeToken = null;
        _queuedToken = null;
        _lastPlaylistToken = null;
        _audioProxy.release(activeProxy);
        _audioProxy.release(queuedProxy);
      }
    });
  }

  @override
  Future<void> dispose() async {
    try {
      await _playlistSubscription.cancel();
      await _player.dispose();
    } finally {
      _activeProxyUrl = null;
      _queuedProxyUrl = null;
      _activeToken = null;
      _queuedToken = null;
      await _userPauseRequests.close();
      await _autoAdvancedTokens.close();
      await _audioProxy.close();
    }
  }

  // -------------------------------------------------------------------------
  // 均衡器：mpv 的 FFmpeg `equalizer` 滤波器
  // -------------------------------------------------------------------------

  @override
  Future<List<EqualizerBandInfo>> getEqualizerBands() async {
    return _equalizerFrequencies
        .map((frequency) => EqualizerBandInfo(centerFrequencyHz: frequency))
        .toList(growable: false);
  }

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    _equalizerEnabled = enabled;
    if (enabled) _msebEnabled = false;
    await _applyAudioEffects();
  }

  @override
  Future<void> setEqualizerBandGain(int index, double gain) async {
    if (index < 0 || index >= _equalizerGains.length) return;
    final gains = List<double>.of(_equalizerGains);
    gains[index] = gain.clamp(-12.0, 12.0);
    _equalizerGains = gains;
    await _applyAudioEffects();
  }

  @override
  Future<void> configureFade({
    Duration fadeIn = Duration.zero,
    Duration? fadeOutStart,
    Duration? fadeOutDuration,
  }) async {
    final normalizedFadeIn = fadeIn > Duration.zero ? fadeIn : Duration.zero;
    final hasFadeOut =
        fadeOutStart != null &&
        fadeOutDuration != null &&
        fadeOutDuration > Duration.zero;
    final nextFadeOutStart = hasFadeOut
        ? (fadeOutStart < Duration.zero ? Duration.zero : fadeOutStart)
        : null;
    final nextFadeOutDuration = hasFadeOut ? fadeOutDuration : null;
    if (_fadeInDuration == normalizedFadeIn &&
        _fadeOutStart == nextFadeOutStart &&
        _fadeOutDuration == nextFadeOutDuration) {
      return;
    }
    _fadeInDuration = normalizedFadeIn;
    _fadeOutStart = nextFadeOutStart;
    _fadeOutDuration = nextFadeOutDuration;
    await _applyAudioEffects();
  }

  @override
  Future<void> configureLoudness({
    required LoudnessMode mode,
    double preampDb = 0,
    double fallbackDb = 0,
    double targetLufs = -16,
  }) {
    final nextPreamp = preampDb.clamp(-24.0, 24.0).toDouble();
    final nextFallback = fallbackDb.clamp(-24.0, 24.0).toDouble();
    final nextTarget = targetLufs.clamp(-24.0, -12.0).toDouble();
    if (_loudnessMode == mode &&
        _loudnessPreampDb == nextPreamp &&
        _loudnessFallbackDb == nextFallback &&
        _loudnessTargetLufs == nextTarget) {
      return Future<void>.value();
    }
    _loudnessMode = mode;
    _loudnessPreampDb = nextPreamp;
    _loudnessFallbackDb = nextFallback;
    _loudnessTargetLufs = nextTarget;
    final operation = _loudnessConfigTail.then((_) async {
      final replayGainMode = switch (_loudnessMode) {
        LoudnessMode.off || LoudnessMode.dynamic => mpv.ReplayGain.no,
        LoudnessMode.track => mpv.ReplayGain.track,
        LoudnessMode.album => mpv.ReplayGain.album,
      };
      try {
        await _player.setReplayGain(
          mpv.ReplayGainSettings(
            mode: replayGainMode,
            preamp: _loudnessPreampDb,
            clip: false,
            fallback: _loudnessFallbackDb,
          ),
        );
      } catch (error) {
        debugPrint('应用 ReplayGain 失败: $error');
      }
      await _applyAudioEffects();
    });
    _loudnessConfigTail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace _) {
        debugPrint('应用响度归一化失败: $error');
      },
    );
    return operation;
  }

  @override
  Future<void> configureSpatial({
    bool stereoWidenEnabled = false,
    double stereoWidenIntensity = 0.5,
    bool surroundEnabled = false,
    double surroundIntensity = 0.5,
    bool ambienceEnabled = false,
    double ambienceIntensity = 0.5,
  }) async {
    final nextStereoEnabled = stereoWidenEnabled;
    final nextSurroundEnabled = !nextStereoEnabled && surroundEnabled;
    final nextAmbienceEnabled =
        !nextStereoEnabled && !nextSurroundEnabled && ambienceEnabled;
    final nextStereo = stereoWidenIntensity.clamp(0.0, 1.0).toDouble();
    final nextSurround = surroundIntensity.clamp(0.0, 1.0).toDouble();
    final nextAmbience = ambienceIntensity.clamp(0.0, 1.0).toDouble();
    if (_stereoWidenEnabled == nextStereoEnabled &&
        _stereoWidenIntensity == nextStereo &&
        _surroundEnabled == nextSurroundEnabled &&
        _surroundIntensity == nextSurround &&
        _ambienceEnabled == nextAmbienceEnabled &&
        _ambienceIntensity == nextAmbience) {
      return;
    }
    _stereoWidenEnabled = nextStereoEnabled;
    _stereoWidenIntensity = nextStereo;
    _surroundEnabled = nextSurroundEnabled;
    _surroundIntensity = nextSurround;
    _ambienceEnabled = nextAmbienceEnabled;
    _ambienceIntensity = nextAmbience;
    await _applyAudioEffects();
  }

  @override
  Future<void> configureBassEnhancement({
    required bool enabled,
    double intensity = 0.5,
  }) async {
    final nextIntensity = intensity.clamp(0.0, 1.0).toDouble();
    if (_bassEnhancementEnabled == enabled &&
        _bassEnhancementIntensity == nextIntensity) {
      return;
    }
    _bassEnhancementEnabled = enabled;
    _bassEnhancementIntensity = nextIntensity;
    await _applyAudioEffects();
  }

  @override
  Future<void> configureDynamics({
    bool compressorEnabled = false,
    double compressorThresholdDb = -24,
    double compressorRatio = 2,
    bool limiterEnabled = false,
    double limiterCeilingDb = -1.5,
  }) async {
    final nextThreshold = compressorThresholdDb.clamp(-48.0, 0.0).toDouble();
    final nextRatio = compressorRatio.clamp(1.0, 8.0).toDouble();
    final nextCeiling = limiterCeilingDb.clamp(-12.0, 0.0).toDouble();
    if (_compressorEnabled == compressorEnabled &&
        _compressorThresholdDb == nextThreshold &&
        _compressorRatio == nextRatio &&
        _limiterEnabled == limiterEnabled &&
        _limiterCeilingDb == nextCeiling) {
      return;
    }
    _compressorEnabled = compressorEnabled;
    _compressorThresholdDb = nextThreshold;
    _compressorRatio = nextRatio;
    _limiterEnabled = limiterEnabled;
    _limiterCeilingDb = nextCeiling;
    await _applyAudioEffects();
  }

  static double _dbToLinear(
    double db, {
    required double min,
    required double max,
  }) {
    final linear = math.pow(10.0, db / 20.0).toDouble();
    return linear.clamp(min, max).toDouble();
  }

  @override
  Future<void> configureMseb({
    required bool enabled,
    required List<double> values,
  }) async {
    final normalized = List<double>.filled(MsebBand.values.length, 0);
    for (var i = 0; i < normalized.length; i++) {
      final value = i < values.length ? values[i] : 0.0;
      normalized[i] = value.clamp(-1.0, 1.0).toDouble();
    }
    if (_msebEnabled == enabled && _listEqualsDouble(_msebValues, normalized)) {
      return;
    }
    _msebEnabled = enabled;
    _msebValues = normalized;
    if (enabled) _equalizerEnabled = false;
    await _applyAudioEffects();
  }

  List<mpv.AudioEffect> _buildMsebEffects() {
    final v = _msebValues;
    double value(int index) => v[index];
    final temperature = value(MsebBand.overallTemperature.index);
    return <mpv.AudioEffect>[
      // Overall temperature: warm/cool tilt via opposing low/high shelves.
      mpv.LowshelfEffect(
        frequency: 100,
        gain: temperature * 4.0,
        width: 0.7071,
        widthType: mpv.LowshelfWidthType.q,
      ),
      mpv.HighshelfEffect(
        frequency: 4000,
        gain: -temperature * 4.0,
        width: 0.7071,
        widthType: mpv.HighshelfWidthType.q,
      ),
      // Bass extension: low shelf 70Hz Q 0.7071.
      mpv.LowshelfEffect(
        frequency: 70,
        gain: value(MsebBand.bassExtension.index) * 10.0,
        width: 0.7071,
        widthType: mpv.LowshelfWidthType.q,
      ),
      // Bass texture: peaking 100Hz Q 0.85.
      mpv.EqualizerEffect(
        frequency: 100,
        gain: value(MsebBand.bassTexture.index) * 10.0,
        width: 0.85,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Note thickness: peaking 200Hz Q 0.667.
      mpv.EqualizerEffect(
        frequency: 200,
        gain: value(MsebBand.noteThickness.index) * 10.0,
        width: 0.667,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Vocals: peaking 650Hz Q 0.4.
      mpv.EqualizerEffect(
        frequency: 650,
        gain: value(MsebBand.vocals.index) * 10.0,
        width: 0.4,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Female overtones: peaking 3000Hz Q 1.414.
      mpv.EqualizerEffect(
        frequency: 3000,
        gain: value(MsebBand.femaleOvertones.index) * 10.0,
        width: 1.414,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Sibilance LF: peaking 5800Hz Q 1.0.
      mpv.EqualizerEffect(
        frequency: 5800,
        gain: value(MsebBand.sibilanceLf.index) * 10.0,
        width: 1.0,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Sibilance HF: peaking 9200Hz Q 1.0.
      mpv.EqualizerEffect(
        frequency: 9200,
        gain: value(MsebBand.sibilanceHf.index) * 10.0,
        width: 1.0,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Impulse response: peaking 7500Hz Q 0.4.
      mpv.EqualizerEffect(
        frequency: 7500,
        gain: value(MsebBand.impulseResponse.index) * 10.0,
        width: 0.4,
        widthType: mpv.EqualizerWidthType.q,
      ),
      // Air: high shelf 10kHz Q 0.7071.
      mpv.HighshelfEffect(
        frequency: 10000,
        gain: value(MsebBand.air.index) * 10.0,
        width: 0.7071,
        widthType: mpv.HighshelfWidthType.q,
      ),
    ];
  }

  static bool _listEqualsDouble(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 0.000001) return false;
    }
    return true;
  }

  Future<void> _applyAudioEffects() {
    // 构造当时的快照；滤波器写入串行化，避免构造/open/设置页三者竞争
    // 导致后一次写入被前一次覆盖。
    final effects = <mpv.AudioEffect>[
      if (_fadeInDuration > Duration.zero)
        mpv.AfadeEffect(
          type: mpv.AfadeType.in_,
          curve: mpv.AfadeCurve.qua,
          duration: _fadeInDuration,
        ),
      if (_loudnessMode == LoudnessMode.dynamic)
        mpv.LoudnormEffect(
          i: _loudnessTargetLufs,
          tp: -1.5,
          lra: 11,
          linear: false,
        ),
      if (_msebEnabled)
        ..._buildMsebEffects()
      else if (_equalizerEnabled)
        for (var i = 0; i < _equalizerFrequencies.length; i++)
          mpv.EqualizerEffect(
            frequency: _equalizerFrequencies[i],
            gain: _equalizerGains[i],
            width: 1.4,
            widthType: mpv.EqualizerWidthType.q,
          ),
      if (_bassEnhancementEnabled && _bassEnhancementIntensity > 0)
        mpv.VirtualbassEffect(
          cutoff: 250.0,
          strength: 0.5 + _bassEnhancementIntensity * 2.5,
        ),
      if (_stereoWidenEnabled && _stereoWidenIntensity > 0)
        mpv.ExtrastereoEffect(m: 1.0 + _stereoWidenIntensity, c: true),
      if (_surroundEnabled && _surroundIntensity > 0)
        mpv.SurroundEffect(
          chlIn: 'stereo',
          chlOut: '5.1',
          allx: 0.5 + _surroundIntensity * 2.0,
          ally: 0.5 + _surroundIntensity * 2.0,
          smooth: _surroundIntensity * 0.5,
          focus: _surroundIntensity * 0.6,
        ),
      if (_ambienceEnabled && _ambienceIntensity > 0) ...<mpv.AudioEffect>[
        // 轻量空间氛围：带延迟反馈的立体声扩展 + 极低强度早期反射。
        mpv.StereowidenEffect(
          crossfeed: 0.15 + _ambienceIntensity * 0.25,
          delay: 18.0,
          drymix: 0.88 - _ambienceIntensity * 0.16,
          feedback: 0.12 + _ambienceIntensity * 0.22,
        ),
        mpv.AechoEffect(
          inGain: 1.0,
          outGain: 1.0,
          delays: '23|47|79',
          decays: '0.12|0.07|0.04',
        ),
      ],
      if (_compressorEnabled)
        mpv.AcompressorEffect(
          threshold: _dbToLinear(
            _compressorThresholdDb,
            min: 0.000976563,
            max: 1.0,
          ),
          ratio: _compressorRatio,
          attack: 20.0,
          release: 250.0,
          knee: 2.82843,
        ),
      if (_limiterEnabled)
        mpv.AlimiterEffect(
          limit: _dbToLinear(_limiterCeilingDb, min: 0.0625, max: 1.0),
          level: false,
          latency: true,
        )
      else if (_msebEnabled || _ambienceEnabled || _bassEnhancementEnabled)
        const mpv.AlimiterEffect(limit: 0.95, level: false, latency: true),
      if (_fadeOutStart != null && _fadeOutDuration != null)
        mpv.AfadeEffect(
          type: mpv.AfadeType.out,
          curve: mpv.AfadeCurve.tri,
          duration: _fadeOutDuration!,
          startTime: _fadeOutStart!,
        ),
    ];
    final operation = _effectWriteTail.then(
      (_) => _player.setAudioEffects(effects),
    );
    _effectWriteTail = operation.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('应用音频效果失败: $error');
      },
    );
    return _effectWriteTail;
  }

  static PlaybackPhase _mapPhase(mpv.MpvPlaybackState state) {
    return switch (state) {
      mpv.MpvPlaybackState.idle => PlaybackPhase.idle,
      mpv.MpvPlaybackState.loading => PlaybackPhase.loading,
      mpv.MpvPlaybackState.buffering => PlaybackPhase.buffering,
      mpv.MpvPlaybackState.playing => PlaybackPhase.ready,
      mpv.MpvPlaybackState.paused => PlaybackPhase.ready,
      mpv.MpvPlaybackState.completed => PlaybackPhase.completed,
    };
  }
}
