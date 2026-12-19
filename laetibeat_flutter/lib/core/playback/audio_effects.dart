/// 音频效果控制接口。
///
/// 上层设置页只依赖这个接口；具体引擎支持时实现它。
class EqualizerBandInfo {
  const EqualizerBandInfo({required this.centerFrequencyHz});

  final double centerFrequencyHz;
}

abstract interface class AudioEffectsController {
  /// 返回当前后端实际提供的均衡器频段。
  Future<List<EqualizerBandInfo>> getEqualizerBands();

  /// 开启/关闭均衡器。
  Future<void> setEqualizerEnabled(bool enabled);

  /// 设置某个频段的增益，单位 dB。
  Future<void> setEqualizerBandGain(int index, double gain);
}

/// 基于音频滤镜链的淡入淡出控制（mpv/FFmpeg `afade`）。
abstract interface class FadeEffectsController {
  /// 配置当前曲目的淡入与淡出滤镜。
  ///
  /// [fadeIn] 为轨首淡入时长，`Duration.zero` 关闭；
  /// [fadeOutStart] 与 [fadeOutDuration] 同时为空或非正时关闭淡出。
  Future<void> configureFade({
    Duration fadeIn = Duration.zero,
    Duration? fadeOutStart,
    Duration? fadeOutDuration,
  });
}

/// 响度归一化模式：
/// - [off]：关闭
/// - [track]：ReplayGain 按曲目
/// - [album]：ReplayGain 按专辑
/// - [dynamic]：FFmpeg loudnorm 动态响度均衡（适用于无标签/在线音频）
enum LoudnessMode { off, track, album, dynamic }

/// 响度归一化控制。
abstract interface class LoudnessController {
  Future<void> configureLoudness({
    required LoudnessMode mode,
    double preampDb = 0,
    double fallbackDb = 0,
    double targetLufs = -16,
  });
}

/// 声场效果控制：立体声扩展、空间氛围与环绕声（三者互斥）。
abstract interface class SpatialEffectsController {
  Future<void> configureSpatial({
    bool stereoWidenEnabled = false,
    double stereoWidenIntensity = 0.5,
    bool surroundEnabled = false,
    double surroundIntensity = 0.5,
    bool ambienceEnabled = false,
    double ambienceIntensity = 0.5,
  });
}

/// MSEB（MageSound 8-Ball 风格）参数均衡器的滑块顺序。
enum MsebBand {
  overallTemperature,
  bassExtension,
  bassTexture,
  noteThickness,
  vocals,
  femaleOvertones,
  sibilanceLf,
  sibilanceHf,
  impulseResponse,
  air,
}

/// MSEB 调音控制。每个滑块值为归一化的 -1..1。
abstract interface class MsebController {
  Future<void> configureMseb({
    required bool enabled,
    required List<double> values,
  });
}

/// 虚拟低音增强控制。
abstract interface class BassEnhancementController {
  Future<void> configureBassEnhancement({
    required bool enabled,
    double intensity = 0.5,
  });
}

/// 动态范围与失真控制：压缩器 + 限幅器。
abstract interface class DynamicsController {
  Future<void> configureDynamics({
    bool compressorEnabled = false,
    double compressorThresholdDb = -24,
    double compressorRatio = 2,
    bool limiterEnabled = false,
    double limiterCeilingDb = -1.5,
  });
}
