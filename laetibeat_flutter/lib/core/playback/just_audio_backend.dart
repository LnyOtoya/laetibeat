import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:laetibeat/widgets/player/playback_backend.dart';

import 'audio_effects.dart';
import 'audio_interruption_resume_intent.dart';
import 'online_audio_https_proxy.dart';

/// Android/iOS 播放后端。
///
/// 桌面端继续使用 media_kit；移动端使用 just_audio + audio_service。
class JustAudioBackend implements PlaybackBackend, AudioEffectsController {
  JustAudioBackend() {
    unawaited(_configureAudioSession());
    unawaited(_prepareEqualizer());
  }

  final ja.AndroidEqualizer _equalizer = ja.AndroidEqualizer();
  final OnlineAudioHttpsProxy _audioProxy = OnlineAudioHttpsProxy();
  final AudioInterruptionResumeIntent _interruptionResumeIntent =
      AudioInterruptionResumeIntent();
  String? _activeProxyUrl;
  late final ja.AudioPlayer _player = ja.AudioPlayer(
    audioPipeline: ja.AudioPipeline(
      androidAudioEffects: <ja.AndroidAudioEffect>[_equalizer],
    ),
  );
  StreamSubscription<AudioInterruptionEvent>? _interruptionSubscription;
  StreamSubscription<void>? _noisySubscription;
  double _userVolume = 1.0;
  double _duckFactor = 1.0;

  List<ja.AndroidEqualizerBand>? _equalizerBands;
  bool _equalizerEnabled = false;
  List<double> _equalizerGains = List<double>.filled(5, 0);

  Future<void> _prepareEqualizer() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final parameters = await _equalizer.parameters;
      _equalizerBands = parameters.bands;
      final previousGains = _equalizerGains;
      _equalizerGains = List<double>.generate(
        parameters.bands.length,
        (index) => index < previousGains.length ? previousGains[index] : 0,
      );
      await _equalizer.setEnabled(_equalizerEnabled);
      for (
        var i = 0;
        i < _equalizerBands!.length;
        i++
      ) {
        await _equalizerBands![i].setGain(_equalizerGains[i]);
      }
    } catch (e) {
      // Some Android devices may not expose an equalizer.
      debugPrint('初始化均衡器失败: $e');
    }
  }

  @override
  Future<List<EqualizerBandInfo>> getEqualizerBands() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const <EqualizerBandInfo>[];
    }
    final parameters = await _equalizer.parameters;
    return parameters.bands
        .map(
          (band) => EqualizerBandInfo(
            centerFrequencyHz: band.centerFrequency,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    _equalizerEnabled = enabled;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _equalizer.setEnabled(enabled);
    } catch (e) {
      debugPrint('切换均衡器失败: $e');
    }
  }

  @override
  Future<void> setEqualizerBandGain(int index, double gain) async {
    if (index < 0 || index >= _equalizerGains.length) return;
    _equalizerGains[index] = gain;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final bands = _equalizerBands;
    if (bands == null || index >= bands.length) return;
    try {
      await bands[index].setGain(gain);
    } catch (e) {
      debugPrint('设置均衡器频段失败: $e');
    }
  }

  Future<void> _configureAudioSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _interruptionSubscription = session.interruptionEventStream.listen((
      AudioInterruptionEvent event,
    ) {
      if (event.type == AudioInterruptionType.duck) {
        _duckFactor = event.begin ? 0.2 : 1.0;
        unawaited(_applyVolume());
        return;
      }

      if (event.type == AudioInterruptionType.unknown) {
        if (event.begin) {
          _interruptionResumeIntent.cancel();
          unawaited(_player.pause());
        }
        return;
      }

      if (event.type != AudioInterruptionType.pause) return;
      if (event.begin) {
        _interruptionResumeIntent.interruptionBegan(
          wasPlaying: _player.playing,
        );
        unawaited(_player.pause());
        return;
      }

      if (_interruptionResumeIntent.interruptionEnded()) {
        unawaited(_player.play());
      }
    });

    _noisySubscription = session.becomingNoisyEventStream.listen((_) {
      _interruptionResumeIntent.userRequestedPause();
      unawaited(_player.pause());
    });
  }

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration> get durationStream => _player.durationStream
      .where(
        (Duration? duration) => duration != null && duration > Duration.zero,
      )
      .map((Duration? duration) => duration!);

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<void> get completedStream => _player.processingStateStream
      .where(
        (ja.ProcessingState state) => state == ja.ProcessingState.completed,
      )
      .map((_) {});

  @override
  Stream<PlaybackPhase> get phaseStream => _player.processingStateStream.map(
    (state) => switch (state) {
      ja.ProcessingState.idle => PlaybackPhase.idle,
      ja.ProcessingState.loading => PlaybackPhase.loading,
      ja.ProcessingState.buffering => PlaybackPhase.buffering,
      ja.ProcessingState.ready => PlaybackPhase.ready,
      ja.ProcessingState.completed => PlaybackPhase.completed,
    },
  );

  @override
  Stream<Duration> get bufferedPositionStream =>
      _player.bufferedPositionStream;

  @override
  Stream<String> get errorStream => _player.errorStream.map(
    (error) => error.message ?? '播放失败',
  );

  @override
  Stream<AudioDeviceInfo> get audioDeviceStream =>
      const Stream<AudioDeviceInfo>.empty();

  @override
  Stream<List<AudioDeviceInfo>> get audioDevicesStream =>
      const Stream<List<AudioDeviceInfo>>.empty();

  @override
  Stream<AudioParamsInfo> get audioParamsStream =>
      const Stream<AudioParamsInfo>.empty();

  @override
  Stream<double?> get audioBitrateStream => const Stream<double?>.empty();

  @override
  Future<void> setAudioDevice(String id) async {
    // just_audio 使用系统默认路由，移动端不提供设备切换面板。
  }

  @override
  Future<void> open(PlaybackTrack track, {bool play = true}) async {
    final proxyUrl = track.enforceHttps
        ? await _audioProxy.register(track.uri, headers: track.headers)
        : null;
    try {
      await _player.setAudioSource(
        ja.AudioSource.uri(
          Uri.parse(proxyUrl ?? track.uri),
          headers: proxyUrl == null && track.headers.isNotEmpty
              ? track.headers
              : null,
        ),
      );
    } on Object {
      _audioProxy.release(proxyUrl);
      rethrow;
    }
    final previousProxyUrl = _activeProxyUrl;
    _activeProxyUrl = proxyUrl;
    _audioProxy.release(previousProxyUrl);
    if (play) {
      await this.play();
    }
  }

  @override
  Future<void> play() {
    _interruptionResumeIntent.userRequestedPlay();
    // just_audio's play future completes when playback is paused or stopped,
    // not when playback starts. Keep it observed for errors without blocking
    // the caller's fade-in sequence for the duration of the track.
    return JustAudioBackend.launchJustAudioPlayback(
      _player.play,
      onError: (error) => debugPrint('启动音频播放失败: $error'),
    );
  }

  @override
  void onPauseRequested() {
    _interruptionResumeIntent.userRequestedPause();
  }

  @override
  Future<void> pause() {
    onPauseRequested();
    return _player.pause();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolume(double volume) async {
    _userVolume = volume.clamp(0.0, 1.0);
    await _applyVolume();
  }

  Future<void> _applyVolume() {
    return _player.setVolume((_userVolume * _duckFactor).clamp(0.0, 1.0));
  }

  @override
  Future<void> stop() async {
    onPauseRequested();
    try {
      await _player.stop();
    } finally {
      _audioProxy.release(_activeProxyUrl);
      _activeProxyUrl = null;
    }
  }

  @visibleForTesting
  static Future<void> launchJustAudioPlayback(
    Future<void> Function() startPlayback, {
    required void Function(Object error) onError,
  }) {
    unawaited(
      startPlayback().catchError((Object error) {
        onError(error);
      }),
    );
    return Future<void>.value();
  }

  @override
  Future<void> dispose() async {
    try {
      await _interruptionSubscription?.cancel();
      await _noisySubscription?.cancel();
      await _player.dispose();
    } finally {
      _activeProxyUrl = null;
      await _audioProxy.close();
    }
  }
}
