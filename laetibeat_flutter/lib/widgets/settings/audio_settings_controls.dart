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
class EqualizerSettingsPanel extends StatefulWidget {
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
  State<EqualizerSettingsPanel> createState() => _EqualizerSettingsPanelState();
}

class _EqualizerSettingsPanelState extends State<EqualizerSettingsPanel> {
  late int _page;
  late final PageController _pageController;

  int get _pageCount =>
      (widget.settings.gains.length / EqualizerSettingsPanel.visibleBands)
          .ceil();

  @override
  void initState() {
    super.initState();
    _page = _targetPageForPreset(widget.settings);
    _pageController = PageController(initialPage: _page);
  }

  @override
  void didUpdateWidget(covariant EqualizerSettingsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settings.preset != null &&
        widget.settings.preset != oldWidget.settings.preset) {
      _animateToPage(_targetPageForPreset(widget.settings));
      return;
    }
    if (_page >= _pageCount && _pageCount > 0) {
      _animateToPage(0);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// 预设变化时跳到增益变化最明显的页面，避免高音预设停留在低频页。
  int _targetPageForPreset(EqualizerSettings settings) {
    var maxIndex = 0;
    var maxAbsGain = 0.0;
    for (var i = 0; i < settings.gains.length; i++) {
      final absGain = settings.gains[i].abs();
      if (absGain > maxAbsGain) {
        maxAbsGain = absGain;
        maxIndex = i;
      }
    }
    return maxIndex ~/ EqualizerSettingsPanel.visibleBands;
  }

  void _animateToPage(int page) {
    final target = page.clamp(0, _pageCount > 0 ? _pageCount - 1 : 0);
    if (target == _page) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final settings = widget.settings;

    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          M3EChipGroup(
            groupLabel: widget.l10n.equalizerPresets,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final preset in EqualizerPreset.values)
                  M3EChip(
                    label: equalizerPresetLabel(widget.l10n, preset),
                    type: M3EChipType.filter,
                    selected: settings.preset == preset,
                    onPressed: settings.enabled
                        ? () => widget.onPresetSelected(preset)
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 228,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const <PointerDeviceKind>{
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pageCount,
                onPageChanged: (int page) => setState(() => _page = page),
                itemBuilder: (BuildContext context, int page) {
                  final start = page * EqualizerSettingsPanel.visibleBands;
                  final end = (start + EqualizerSettingsPanel.visibleBands)
                      .clamp(0, settings.gains.length);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (
                        var i = start;
                        i < start + EqualizerSettingsPanel.visibleBands;
                        i++
                      )
                        Expanded(
                          child: i < end
                              ? EqualizerBandSlider(
                                  frequency: settings.frequencies[i],
                                  gain: settings.gains[i],
                                  enabled: settings.enabled,
                                  onChanged: (double value) =>
                                      widget.onBandGainChanged(i, value),
                                )
                              : const SizedBox.shrink(),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          if (_pageCount > 1) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (var i = 0; i < _pageCount; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      width: i == _page ? 16 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Center(
            child: M3EButton(
              label: Text(widget.l10n.equalizerReset),
              style: M3EButtonStyle.tonal,
              size: M3EButtonSize.sm,
              shape: M3EButtonShape.round,
              onPressed: widget.onReset,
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
