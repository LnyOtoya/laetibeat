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
