import 'dart:async';

import 'package:media_kit/media_kit.dart' as mk;

import '../../core/playback/online_audio_https_proxy.dart';

// ---------------------------------------------------------------------------
// 播放后端抽象
// ---------------------------------------------------------------------------
// 上层 player_provider / UI 只依赖 PlaybackBackend 这个拼口,不与具体引擎耦合。
// 这样"按平台各插各的后端"就能成立:
//   * Linux/桌面  -> MediaKitBackend(libmpv+FFmpeg, 本次首发)
//   * Android     -> 未来各自平插(Media3/just_audio+audio_service 等)
// 新增平台=新增一个 backend 实现,不动上层。

/// 交给后端播放的单条曲目
class PlaybackTrack {
  /// 播放源 URI。
  final String uri;

  /// 从元数据粗读出的时长,用于引擎给出真实时长前的兜底展示
  final Duration fallbackDuration;

  /// 当前 URL 是否只是试听片段。
  final bool isPreview;

  /// 网易云曲目是否通过网易云完整音源播放，而非试听或后备音源。
  final bool isNeteaseScrobbleEligible;

  /// 播放来源，用于本地听歌足迹区分原生、洛雪后备和试听。
  final String? playbackOrigin;

  /// 在线音源需要随请求携带的头部（Referer / User-Agent 等）。
  final Map<String, String> headers;

  /// 在线音源需要经过本机 HTTPS-only 转发器。
  final bool enforceHttps;

  const PlaybackTrack({
    required this.uri,
    this.fallbackDuration = Duration.zero,
    this.isPreview = false,
    this.isNeteaseScrobbleEligible = false,
    this.playbackOrigin,
    this.headers = const <String, String>{},
    this.enforceHttps = false,
  });
}

/// 音频输出设备。id 为设备的唯一标识(name),name 为可读名称。
/// 独立于具体引擎(id/name),避免上层耦合 media_kit。
class AudioDeviceInfo {
  final String id;
  final String name;
  const AudioDeviceInfo(this.id, this.name);
}

/// 当前媒体的音频参数(声道/采样率/格式)。全部可空,引擎未给时上层自行兜底。
class AudioParamsInfo {
  final String? format;
  final int? sampleRate;
  final int? channelCount;
  const AudioParamsInfo({this.format, this.sampleRate, this.channelCount});
}

/// 引擎处理阶段，用于媒体通知、锁屏和播放页状态。
enum PlaybackPhase { idle, loading, buffering, ready, completed, error }

/// 播放后端最低能力集合
abstract class PlaybackBackend {
  /// 播放进度流(毫秒级实时)
  Stream<Duration> get positionStream;

  /// 真实时长流(引擎解析媒体后发出)
  Stream<Duration> get durationStream;

  /// 播放/暂停状态流
  Stream<bool> get playingStream;

  /// 单曲播完事件流(用于自动切下一首)
  Stream<void> get completedStream;

  /// 引擎处理阶段流(idle/loading/buffering/ready/completed)
  Stream<PlaybackPhase> get phaseStream;

  /// 已缓冲到的位置
  Stream<Duration> get bufferedPositionStream;

  /// 引擎级错误流；可恢复错误不应直接中断播放。
  Stream<String> get errorStream;

  /// 当前音频输出设备流(切换/被系统改用时通知)
  Stream<AudioDeviceInfo> get audioDeviceStream;

  /// 当前可用音频设备列表流(插拔/后端起播后更新)
  Stream<List<AudioDeviceInfo>> get audioDevicesStream;

  /// 当前媒体音频参数流(声道/采样率/格式)
  Stream<AudioParamsInfo> get audioParamsStream;

  /// 当前媒体音频码率流(Kbps,引擎未解析时为 null)
  Stream<double?> get audioBitrateStream;

  /// 切换音频输出设备(id 即设备的唯一标识)
  Future<void> setAudioDevice(String id);

  /// 装载一首曲目。[play] 为 false 时只加载不播放(用于恢复上次进度)。
  Future<void> open(PlaybackTrack track, {bool play = true});

  /// Requests playback; completes when the command is issued, not when the
  /// track finishes.
  Future<void> play();

  /// Called as soon as the user requests pause, before any fade-out delay.
  void onPauseRequested();

  Future<void> pause();

  Future<void> seek(Duration position);

  /// 设置播放器输出音量，范围 0..1。淡入淡出由上层调用。
  Future<void> setVolume(double volume);

  Future<void> stop();

  Future<void> dispose();
}

// 具体后端的创建由 bootstrap 通过 playbackBackendProvider 注入，
// 播放状态层不再直接依赖 MediaKitBackend。

// ---------------------------------------------------------------------------
// media_kit 实现(Linux/桌面首发)
// ---------------------------------------------------------------------------

/// media_kit(libmpv + FFmpeg)后端
class MediaKitBackend implements PlaybackBackend {
  MediaKitBackend() {
    // 幂等:只在首次真正初始化原生引擎
    mk.MediaKit.ensureInitialized();
  }

  late final mk.Player _player = mk.Player();
  final OnlineAudioHttpsProxy _audioProxy = OnlineAudioHttpsProxy();
  String? _activeProxyUrl;

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream =>
      _player.stream.duration.where((d) => d > Duration.zero);

  @override
  Stream<bool> get playingStream => _player.stream.playing;

  @override
  Stream<void> get completedStream =>
      _player.stream.completed.where((done) => done).map((_) {});

  @override
  Stream<PlaybackPhase> get phaseStream => _player.stream.buffering.map(
    (buffering) => buffering ? PlaybackPhase.buffering : PlaybackPhase.ready,
  );

  @override
  Stream<Duration> get bufferedPositionStream => _player.stream.buffer;

  @override
  Stream<String> get errorStream => _player.stream.error;

  @override
  Stream<AudioDeviceInfo> get audioDeviceStream => _player.stream.audioDevice
      .map((d) => AudioDeviceInfo(d.name, d.description));

  @override
  Stream<List<AudioDeviceInfo>> get audioDevicesStream =>
      _player.stream.audioDevices.map(
        (list) =>
            list.map((d) => AudioDeviceInfo(d.name, d.description)).toList(),
      );

  @override
  Stream<AudioParamsInfo> get audioParamsStream =>
      _player.stream.audioParams.map(
        (p) => AudioParamsInfo(
          format: p.format,
          sampleRate: p.sampleRate,
          channelCount: p.channelCount,
        ),
      );

  @override
  Stream<double?> get audioBitrateStream => _player.stream.audioBitrate;

  @override
  Future<void> setAudioDevice(String id) =>
      _player.setAudioDevice(mk.AudioDevice(id, ''));

  @override
  Future<void> open(PlaybackTrack track, {bool play = true}) async {
    final proxyUrl = track.enforceHttps
        ? await _audioProxy.register(track.uri, headers: track.headers)
        : null;
    try {
      await _player.open(
        mk.Media(
          proxyUrl ?? track.uri,
          httpHeaders: proxyUrl == null && track.headers.isNotEmpty
              ? track.headers
              : null,
        ),
        play: play,
      );
    } on Object {
      _audioProxy.release(proxyUrl);
      rethrow;
    }
    final previousProxyUrl = _activeProxyUrl;
    _activeProxyUrl = proxyUrl;
    _audioProxy.release(previousProxyUrl);
  }

  @override
  Future<void> play() => _player.play();

  @override
  void onPauseRequested() {}

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
    } finally {
      _audioProxy.release(_activeProxyUrl);
      _activeProxyUrl = null;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await _player.dispose();
    } finally {
      _activeProxyUrl = null;
      await _audioProxy.close();
    }
  }
}
