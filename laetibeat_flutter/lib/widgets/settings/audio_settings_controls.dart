import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../features/settings/equalizer_settings.dart';
import '../../features/settings/fade_settings.dart';
import '../../l10n/generated/app_localizations.dart';

String equalizerPresetLabel(AppLocalizations l10n, EqualizerPreset preset) {
  return switch (preset) {
    EqualizerPreset.flat => l10n.equalizerPresetFlat,
    EqualizerPreset.bassBoost => l10n.equalizerPresetBassBoost,
    EqualizerPreset.vocal => l10n.equalizerPresetVocal,
    EqualizerPreset.trebleBoost => l10n.equalizerPresetTrebleBoost,
  };
}

/// 10 段均衡器面板：预设 chips + 每页 5 段、可左右滑动的竖向滑块。
class EqualizerSettingsPanel extends StatelessWidget {
  const EqualizerSettingsPanel({
    super.key,
    required this.settings,
    required this.l10n,
    required this.onPresetSelected,
    required this.onBandGainChanged,
    required this.onReset,
  });

  final EqualizerSettings settings;
  final AppLocalizations l10n;
  final ValueChanged<EqualizerPreset> onPresetSelected;
  final void Function(int index, double gain) onBandGainChanged;
  final VoidCallback? onReset;

  static const int visibleBands = 5;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);

    return M3ECard(
      variant: M3ECardVariant.filled,
      color: theme.colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          M3EChipGroup(
            groupLabel: l10n.equalizerPresets,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final preset in EqualizerPreset.values)
                  M3EChip(
                    label: equalizerPresetLabel(l10n, preset),
                    type: M3EChipType.filter,
                    selected: settings.preset == preset,
                    onPressed: settings.enabled
                        ? () => onPresetSelected(preset)
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 228,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bandWidth = constraints.maxWidth / visibleBands;
                return ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const <PointerDeviceKind>{
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const PageScrollPhysics(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var i = 0; i < settings.gains.length; i++)
                          SizedBox(
                            width: bandWidth,
                            child: EqualizerBandSlider(
                              frequency: settings.frequencies[i],
                              gain: settings.gains[i],
                              enabled: settings.enabled,
                              onChanged: (double value) =>
                                  onBandGainChanged(i, value),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: M3EButton(
              label: Text(l10n.equalizerReset),
              style: M3EButtonStyle.tonal,
              size: M3EButtonSize.sm,
              shape: M3EButtonShape.round,
              onPressed: onReset,
            ),
          ),
        ],
      ),
    );
  }
}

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
