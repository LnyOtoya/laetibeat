import 'dart:async';

// ---------------------------------------------------------------------------
// 播放后端抽象
// ---------------------------------------------------------------------------
// 上层 player_provider / UI 只依赖 PlaybackBackend 这个拼口,不与具体引擎耦合。
// 所有平台统一使用 MpvAudioBackend(mpv_audio_kit / libmpv)。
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

  /// 后端回传自动切歌事件时使用的唯一标识。
  final String? token;

  const PlaybackTrack({
    required this.uri,
    this.fallbackDuration = Duration.zero,
    this.isPreview = false,
    this.isNeteaseScrobbleEligible = false,
    this.playbackOrigin,
    this.headers = const <String, String>{},
    this.enforceHttps = false,
    this.token,
  });

  PlaybackTrack copyWith({String? token}) {
    return PlaybackTrack(
      uri: uri,
      fallbackDuration: fallbackDuration,
      isPreview: isPreview,
      isNeteaseScrobbleEligible: isNeteaseScrobbleEligible,
      playbackOrigin: playbackOrigin,
      headers: headers,
      enforceHttps: enforceHttps,
      token: token ?? this.token,
    );
  }
}

/// 音频输出设备。id 为设备的唯一标识(name),name 为可读名称。
/// 独立于具体引擎(id/name),避免上层耦合具体播放器。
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

/// 可选能力：把“用户主动暂停”作为事件上报。
///
/// [playingStream] 的状态变化既可能来自用户，也可能来自系统打断；焦点服务
/// 需要区分两者，才能决定打断结束后是否自动恢复。实现该接口的后端会把
/// [PlaybackBackend.onPauseRequested] 转成事件。
abstract interface class UserPauseSource {
  Stream<void> get userPauseRequests;
}

/// 可选能力：临时压低输出音量（系统 duck），不覆盖上层设置的音量。
abstract interface class AudioDuckController {
  /// 1.0 为正常音量，0.0 为静音；与 [PlaybackBackend.setVolume] 的
  /// 用户音量相乘后生效。
  Future<void> setDuckFactor(double factor);
}

/// 可选能力：无缝播放（mpv 原生 gapless + 下一首预取）。
abstract interface class GaplessPlaybackController {
  /// 启用/关闭无缝播放与播放列表预取。
  Future<void> setGaplessEnabled(bool enabled);

  /// 为当前曲目（[afterToken]）预装载下一首；传入 null 清空预装载。
  Future<void> setNextTrack(PlaybackTrack? track, {required String afterToken});

  /// 引擎自动推进到预装载的下一首时发出其 token。
  Stream<String> get autoAdvancedTokenStream;
}

// 具体后端的创建由 bootstrap 通过 playbackBackendProvider 注入，
// 播放状态层不再直接依赖具体引擎。
