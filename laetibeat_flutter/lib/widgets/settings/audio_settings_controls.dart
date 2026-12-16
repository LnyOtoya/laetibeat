import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../features/settings/equalizer_settings.dart';
import '../../features/settings/fade_settings.dart';

/// 桌面端和移动端共用的淡入淡出时长滑块。
class FadeSettingsSlider extends StatelessWidget {
  const FadeSettingsSlider({
    super.key,
    required this.label,
    required this.seconds,
    required this.enabled,
    required this.onChanged,
    this.compact = false,
  });

  final String label;
  final double seconds;
  final bool enabled;
  final ValueChanged<double> onChanged;

  /// 移动端使用更紧凑的标题字号。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final valueStyle = theme.typeScale.labelMedium.copyWith(
      color: enabled ? scheme.primary : scheme.onSurfaceVariant,
    );
    final valueLabel = '${seconds.toStringAsFixed(1)} s';

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : theme.spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: compact
                      ? theme.typeScale.titleSmall.copyWith(
                          color: scheme.onSurface,
                        )
                      : theme.typeScale.bodyMedium,
                ),
              ),
              Text(valueLabel, style: valueStyle),
            ],
          ),
          SizedBox(height: compact ? 4 : 0),
          M3ESlider(
            value: seconds,
            min: 0,
            max: kFadeMaxSeconds,
            divisions: 20,
            size: M3ESliderSize.s,
            enabled: enabled,
            haptic: M3EHapticFeedback.light,
            onChanged: enabled ? onChanged : null,
            semanticLabel: label,
            semanticFormatterCallback: (value) =>
                '${value.toStringAsFixed(1)} s',
          ),
        ],
      ),
    );
  }
}

/// 均衡器单个频段的竖向滑块。
class EqualizerBandSlider extends StatelessWidget {
  const EqualizerBandSlider({
    super.key,
    required this.frequency,
    required this.gain,
    required this.enabled,
    required this.onChanged,
  });

  final double frequency;
  final double gain;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: <Widget>[
        Text(
          formatEqualizerGain(gain),
          style: theme.typeScale.labelSmall.copyWith(
            color: enabled ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: M3ESlider.verticalCentered(
            value: gain,
            min: kEqualizerMinGain,
            max: kEqualizerMaxGain,
            divisions: 24,
            size: M3ESliderSize.s,
            enabled: enabled,
            haptic: M3EHapticFeedback.light,
            onChanged: enabled ? onChanged : null,
            semanticLabel: '$frequency Hz',
            semanticFormatterCallback: (value) =>
                '${formatEqualizerGain(value)} dB',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          formatEqualizerFrequency(frequency),
          style: theme.typeScale.labelSmall.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

String formatEqualizerGain(double value) {
  final rounded = value.toStringAsFixed(0);
  return value > 0 ? '+$rounded' : rounded;
}

String formatEqualizerFrequency(double value) {
  if (value >= 1000) {
    final k = value / 1000;
    return '${k.toStringAsFixed(k == k.roundToDouble() ? 0 : 1)}k';
  }
  return '${value.round()}';
}
