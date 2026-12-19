import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../features/settings/bass_settings.dart';
import '../../features/settings/dynamics_settings.dart';
import '../../features/settings/equalizer_settings.dart';
import '../../features/settings/fade_settings.dart';
import '../../features/settings/loudness_settings.dart';
import '../../features/settings/mseb_settings.dart';
import '../../features/settings/spatial_settings.dart';
import '../../core/playback/audio_effects.dart';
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

String msebPresetLabel(AppLocalizations l10n, MsebPreset preset) {
  return switch (preset) {
    MsebPreset.flat => l10n.msebPresetFlat,
    MsebPreset.vocal => l10n.msebPresetVocal,
    MsebPreset.warm => l10n.msebPresetWarm,
    MsebPreset.bright => l10n.msebPresetBright,
  };
}

String msebBandLabel(AppLocalizations l10n, MsebBand band) {
  return switch (band) {
    MsebBand.overallTemperature => l10n.msebBandTemperature,
    MsebBand.bassExtension => l10n.msebBandBassExtension,
    MsebBand.bassTexture => l10n.msebBandBassTexture,
    MsebBand.noteThickness => l10n.msebBandNoteThickness,
    MsebBand.vocals => l10n.msebBandVocals,
    MsebBand.femaleOvertones => l10n.msebBandFemaleOvertones,
    MsebBand.sibilanceLf => l10n.msebBandSibilanceLf,
    MsebBand.sibilanceHf => l10n.msebBandSibilanceHf,
    MsebBand.impulseResponse => l10n.msebBandImpulseResponse,
    MsebBand.air => l10n.msebBandAir,
  };
}

String formatMsebValue(double value) {
  final scaled = (value * 100).round();
  return scaled > 0 ? '+$scaled' : '$scaled';
}

class MsebBandSlider extends StatelessWidget {
  const MsebBandSlider({
    super.key,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: <Widget>[
        Text(
          formatMsebValue(value),
          style: theme.typeScale.labelSmall.copyWith(
            color: enabled ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: M3ESlider.verticalCentered(
            value: value,
            min: kMsebMinValue,
            max: kMsebMaxValue,
            divisions: 20,
            size: M3ESliderSize.s,
            enabled: enabled,
            haptic: M3EHapticFeedback.light,
            onChanged: enabled ? onChanged : null,
            semanticLabel: label,
            semanticFormatterCallback: (value) => formatMsebValue(value),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 28,
          child: Center(
            child: Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.typeScale.labelSmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// MSEB 参数调音面板：预设 chips + 每页 5 个滑块 + 重置。
class MsebSettingsPanel extends StatefulWidget {
  const MsebSettingsPanel({
    super.key,
    required this.settings,
    required this.l10n,
    required this.interactive,
    required this.onPresetSelected,
    required this.onBandChanged,
    required this.onReset,
  });

  final MsebSettings settings;
  final AppLocalizations l10n;
  final bool interactive;
  final ValueChanged<MsebPreset> onPresetSelected;
  final void Function(MsebBand band, double value) onBandChanged;
  final VoidCallback? onReset;

  static const int visibleBands = 5;

  @override
  State<MsebSettingsPanel> createState() => _MsebSettingsPanelState();
}

class _MsebSettingsPanelState extends State<MsebSettingsPanel> {
  late int _page;
  late final PageController _pageController;

  int get _pageCount =>
      (MsebBand.values.length / MsebSettingsPanel.visibleBands).ceil();

  @override
  void initState() {
    super.initState();
    _page = _targetPage(widget.settings);
    _pageController = PageController(initialPage: _page);
  }

  @override
  void didUpdateWidget(covariant MsebSettingsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settings.preset != null &&
        widget.settings.preset != oldWidget.settings.preset) {
      _animateToPage(_targetPage(widget.settings));
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int _targetPage(MsebSettings settings) {
    var maxIndex = 0;
    var maxAbs = 0.0;
    for (var i = 0; i < settings.values.length; i++) {
      final absValue = settings.values[i].abs();
      if (absValue > maxAbs) {
        maxAbs = absValue;
        maxIndex = i;
      }
    }
    return maxIndex ~/ MsebSettingsPanel.visibleBands;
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              widget.l10n.msebExclusiveHint,
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 12),
          M3EChipGroup(
            groupLabel: widget.l10n.msebPresets,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final preset in MsebPreset.values)
                  M3EChip(
                    label: msebPresetLabel(widget.l10n, preset),
                    type: M3EChipType.filter,
                    selected: settings.preset == preset,
                    onPressed: widget.interactive
                        ? () => widget.onPresetSelected(preset)
                        : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 244,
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
                  final start = page * MsebSettingsPanel.visibleBands;
                  final end = (start + MsebSettingsPanel.visibleBands).clamp(
                    0,
                    MsebBand.values.length,
                  );
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (
                        var i = start;
                        i < start + MsebSettingsPanel.visibleBands;
                        i++
                      )
                        Expanded(
                          child: i < end
                              ? MsebBandSlider(
                                  label: msebBandLabel(
                                    widget.l10n,
                                    MsebBand.values[i],
                                  ),
                                  value: settings.values[i],
                                  enabled: widget.interactive,
                                  onChanged: (double value) => widget
                                      .onBandChanged(MsebBand.values[i], value),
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
              label: Text(widget.l10n.msebReset),
              style: M3EButtonStyle.tonal,
              size: M3EButtonSize.sm,
              shape: M3EButtonShape.round,
              onPressed: widget.interactive ? widget.onReset : null,
            ),
          ),
        ],
      ),
    );
  }
}

String loudnessModeLabel(AppLocalizations l10n, LoudnessMode mode) {
  return switch (mode) {
    LoudnessMode.off => l10n.loudnessModeOff,
    LoudnessMode.track => l10n.loudnessModeTrack,
    LoudnessMode.album => l10n.loudnessModeAlbum,
    LoudnessMode.dynamic => l10n.loudnessModeDynamic,
  };
}

String formatSignedDb(double value) {
  final rounded = value.round();
  if (rounded == 0) return '0 dB';
  return rounded > 0 ? '+$rounded dB' : '$rounded dB';
}

/// 通用设置滑块。
class AudioSettingsSlider extends StatelessWidget {
  const AudioSettingsSlider({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.enabled,
    required this.onChanged,
    this.compact = false,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final bool enabled;
  final ValueChanged<double> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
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
              Text(
                valueLabel,
                style: theme.typeScale.labelMedium.copyWith(
                  color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 4 : 0),
          M3ESlider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            size: M3ESliderSize.s,
            enabled: enabled,
            haptic: M3EHapticFeedback.light,
            onChanged: enabled ? onChanged : null,
            semanticLabel: label,
            semanticFormatterCallback: (_) => valueLabel,
          ),
        ],
      ),
    );
  }
}

/// 响度均衡面板：模式选择 + 预增益/回退增益/目标响度。
class LoudnessSettingsPanel extends StatelessWidget {
  const LoudnessSettingsPanel({
    super.key,
    required this.settings,
    required this.l10n,
    required this.onModeChanged,
    required this.onPreampChanged,
    required this.onFallbackChanged,
    required this.onTargetChanged,
  });

  final LoudnessSettings settings;
  final AppLocalizations l10n;
  final ValueChanged<LoudnessMode> onModeChanged;
  final ValueChanged<double> onPreampChanged;
  final ValueChanged<double> onFallbackChanged;
  final ValueChanged<double> onTargetChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              l10n.loudnessSupporting,
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 12),
          M3EChipGroup(
            groupLabel: l10n.loudnessMode,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final mode in LoudnessMode.values)
                  M3EChip(
                    label: loudnessModeLabel(l10n, mode),
                    type: M3EChipType.filter,
                    selected: settings.mode == mode,
                    onPressed: () => onModeChanged(mode),
                  ),
              ],
            ),
          ),
          if (settings.mode == LoudnessMode.track ||
              settings.mode == LoudnessMode.album) ...<Widget>[
            const SizedBox(height: 8),
            AudioSettingsSlider(
              label: l10n.loudnessPreamp,
              valueLabel: formatSignedDb(settings.preampDb),
              value: settings.preampDb,
              min: kLoudnessMinDb,
              max: kLoudnessMaxDb,
              divisions: 24,
              enabled: true,
              onChanged: onPreampChanged,
            ),
            AudioSettingsSlider(
              label: l10n.loudnessFallback,
              valueLabel: formatSignedDb(settings.fallbackDb),
              value: settings.fallbackDb,
              min: kLoudnessMinDb,
              max: kLoudnessMaxDb,
              divisions: 24,
              enabled: true,
              onChanged: onFallbackChanged,
            ),
          ],
          if (settings.mode == LoudnessMode.dynamic) ...<Widget>[
            const SizedBox(height: 8),
            AudioSettingsSlider(
              label: l10n.loudnessTarget,
              valueLabel: '${settings.targetLufs.toStringAsFixed(0)} LUFS',
              value: settings.targetLufs,
              min: kLoudnessMinTargetLufs,
              max: kLoudnessMaxTargetLufs,
              divisions: 12,
              enabled: true,
              onChanged: onTargetChanged,
            ),
          ],
        ],
      ),
    );
  }
}

String formatSignedDbPrecise(double value) {
  final fixed = value.toStringAsFixed(1);
  if (value.abs() < 0.05) return '0.0 dB';
  return value > 0 ? '+$fixed dB' : '$fixed dB';
}

/// 低音增强面板。
class BassSettingsPanel extends StatelessWidget {
  const BassSettingsPanel({
    super.key,
    required this.settings,
    required this.l10n,
    required this.onEnabledChanged,
    required this.onIntensityChanged,
  });

  final BassEnhancementSettings settings;
  final AppLocalizations l10n;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<double> onIntensityChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SpatialToggleRow(
            icon: M3EIcons.volume_up,
            title: l10n.bassEnhancement,
            supportingText: l10n.bassEnhancementSupporting,
            value: settings.enabled,
            onChanged: onEnabledChanged,
          ),
          AudioSettingsSlider(
            label: l10n.bassEnhancementIntensity,
            valueLabel: '${(settings.intensity * 100).round()}%',
            value: settings.intensity,
            min: 0,
            max: 1,
            divisions: 20,
            enabled: settings.enabled,
            onChanged: onIntensityChanged,
          ),
        ],
      ),
    );
  }
}

/// 动态与失真控制面板：压缩器 + 限幅器。
class DynamicsSettingsPanel extends StatelessWidget {
  const DynamicsSettingsPanel({
    super.key,
    required this.settings,
    required this.l10n,
    required this.onCompressorEnabledChanged,
    required this.onCompressorThresholdChanged,
    required this.onCompressorRatioChanged,
    required this.onLimiterEnabledChanged,
    required this.onLimiterCeilingChanged,
  });

  final DynamicsSettings settings;
  final AppLocalizations l10n;
  final ValueChanged<bool> onCompressorEnabledChanged;
  final ValueChanged<double> onCompressorThresholdChanged;
  final ValueChanged<double> onCompressorRatioChanged;
  final ValueChanged<bool> onLimiterEnabledChanged;
  final ValueChanged<double> onLimiterCeilingChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SpatialToggleRow(
            icon: M3EIcons.compress,
            title: l10n.compressor,
            supportingText: l10n.compressorSupporting,
            value: settings.compressorEnabled,
            onChanged: onCompressorEnabledChanged,
          ),
          AudioSettingsSlider(
            label: l10n.compressorThreshold,
            valueLabel: formatSignedDb(settings.compressorThresholdDb),
            value: settings.compressorThresholdDb,
            min: kCompressorMinThresholdDb,
            max: kCompressorMaxThresholdDb,
            divisions: 48,
            enabled: settings.compressorEnabled,
            onChanged: onCompressorThresholdChanged,
          ),
          AudioSettingsSlider(
            label: l10n.compressorRatio,
            valueLabel: '${settings.compressorRatio.toStringAsFixed(1)}:1',
            value: settings.compressorRatio,
            min: kCompressorMinRatio,
            max: kCompressorMaxRatio,
            divisions: 28,
            enabled: settings.compressorEnabled,
            onChanged: onCompressorRatioChanged,
          ),
          M3EDivider(),
          _SpatialToggleRow(
            icon: M3EIcons.shield,
            title: l10n.limiter,
            supportingText: l10n.limiterSupporting,
            value: settings.limiterEnabled,
            onChanged: onLimiterEnabledChanged,
          ),
          AudioSettingsSlider(
            label: l10n.limiterCeiling,
            valueLabel: formatSignedDbPrecise(settings.limiterCeilingDb),
            value: settings.limiterCeilingDb,
            min: kLimiterMinCeilingDb,
            max: kLimiterMaxCeilingDb,
            divisions: 24,
            enabled: settings.limiterEnabled,
            onChanged: onLimiterCeilingChanged,
          ),
        ],
      ),
    );
  }
}

/// 声场效果面板：立体声扩展、空间氛围与环绕声。
class SpatialSettingsPanel extends StatelessWidget {
  const SpatialSettingsPanel({
    super.key,
    required this.settings,
    required this.l10n,
    required this.onStereoWidenEnabledChanged,
    required this.onStereoWidenIntensityChanged,
    required this.onAmbienceEnabledChanged,
    required this.onAmbienceIntensityChanged,
    required this.onSurroundEnabledChanged,
    required this.onSurroundIntensityChanged,
  });

  final SpatialSettings settings;
  final AppLocalizations l10n;
  final ValueChanged<bool> onStereoWidenEnabledChanged;
  final ValueChanged<double> onStereoWidenIntensityChanged;
  final ValueChanged<bool> onAmbienceEnabledChanged;
  final ValueChanged<double> onAmbienceIntensityChanged;
  final ValueChanged<bool> onSurroundEnabledChanged;
  final ValueChanged<double> onSurroundIntensityChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.spatialExclusiveHint,
            style: theme.typeScale.bodySmall.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          _SpatialToggleRow(
            icon: M3EIcons.spatial_audio,
            title: l10n.stereoWiden,
            supportingText: l10n.stereoWidenSupporting,
            value: settings.stereoWidenEnabled,
            onChanged: settings.surroundEnabled || settings.ambienceEnabled
                ? null
                : onStereoWidenEnabledChanged,
          ),
          AudioSettingsSlider(
            label: l10n.stereoWidenIntensity,
            valueLabel: '${(settings.stereoWidenIntensity * 100).round()}%',
            value: settings.stereoWidenIntensity,
            min: 0,
            max: 1,
            divisions: 20,
            enabled: settings.stereoWidenEnabled,
            onChanged: onStereoWidenIntensityChanged,
          ),
          M3EDivider(),
          _SpatialToggleRow(
            icon: M3EIcons.waves,
            title: l10n.spatialAmbience,
            supportingText: l10n.spatialAmbienceSupporting,
            value: settings.ambienceEnabled,
            onChanged: settings.stereoWidenEnabled || settings.surroundEnabled
                ? null
                : onAmbienceEnabledChanged,
          ),
          AudioSettingsSlider(
            label: l10n.spatialAmbienceIntensity,
            valueLabel: '${(settings.ambienceIntensity * 100).round()}%',
            value: settings.ambienceIntensity,
            min: 0,
            max: 1,
            divisions: 20,
            enabled: settings.ambienceEnabled,
            onChanged: onAmbienceIntensityChanged,
          ),
          M3EDivider(),
          _SpatialToggleRow(
            icon: M3EIcons.surround_sound,
            title: l10n.surroundSound,
            supportingText: l10n.surroundSupporting,
            value: settings.surroundEnabled,
            onChanged: settings.stereoWidenEnabled || settings.ambienceEnabled
                ? null
                : onSurroundEnabledChanged,
          ),
          AudioSettingsSlider(
            label: l10n.surroundIntensity,
            valueLabel: '${(settings.surroundIntensity * 100).round()}%',
            value: settings.surroundIntensity,
            min: 0,
            max: 1,
            divisions: 20,
            enabled: settings.surroundEnabled,
            onChanged: onSurroundIntensityChanged,
          ),
        ],
      ),
    );
  }
}

class _SpatialToggleRow extends StatelessWidget {
  const _SpatialToggleRow({
    required this.icon,
    required this.title,
    required this.supportingText,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String supportingText;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(icon, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.typeScale.titleSmall),
                const SizedBox(height: 2),
                Text(
                  supportingText,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          M3ESwitch(value: value, onChanged: onChanged),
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
