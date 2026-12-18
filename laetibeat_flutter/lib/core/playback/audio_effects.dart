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
