import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../../skins/expressive/design/components/navigation/app_page_bar.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../features/settings/bass_settings.dart';
import '../../../../../features/settings/dynamics_settings.dart';
import '../../../../../features/settings/equalizer_settings.dart';
import '../../../../../features/settings/fade_settings.dart';
import '../../../../../features/settings/gapless_settings.dart';
import '../../../../../features/settings/loudness_settings.dart';
import '../../../../../features/settings/mseb_settings.dart';
import '../../../../../features/settings/spatial_settings.dart';
import '../../../../../widgets/settings/audio_settings_controls.dart';
import '../mobile_settings_section.dart';

/// 移动端“播放器与音频”设置页。
///
/// 均衡器由 mpv/FFmpeg 的 equalizer 滤波器实现，固定为十段。
class MobileAudioSettingsPage extends ConsumerWidget {
  const MobileAudioSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(equalizerSettingsProvider);
    final fade = ref.watch(fadeSettingsProvider);
    final gapless = ref.watch(gaplessSettingsProvider);
    final mseb = ref.watch(msebSettingsProvider);
    final msebNotifier = ref.read(msebSettingsProvider.notifier);
    final loudness = ref.watch(loudnessSettingsProvider);
    final loudnessNotifier = ref.read(loudnessSettingsProvider.notifier);
    final bass = ref.watch(bassEnhancementSettingsProvider);
    final bassNotifier = ref.read(bassEnhancementSettingsProvider.notifier);
    final spatial = ref.watch(spatialSettingsProvider);
    final spatialNotifier = ref.read(spatialSettingsProvider.notifier);
    final dynamics = ref.watch(dynamicsSettingsProvider);
    final dynamicsNotifier = ref.read(dynamicsSettingsProvider.notifier);

    Widget panelHeading(String text) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: 16),
        child: Text(
          text,
          style: theme.typeScale.titleSmall.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppPageBar.settings(
        title: l10n.settingsPlaybackAudio,
        backgroundColor: theme.colorScheme.surface,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          MobileSettingsSection(
            title: l10n.equalizer,
            children: [
              MobileSettingsRow(
                title: l10n.equalizerEnabled,
                supportingText: l10n.equalizerSupporting,
                leading: const Icon(M3EIcons.graphic_eq),
                trailing: M3ESwitch(
                  value: settings.enabled,
                  onChanged: mseb.enabled
                      ? null
                      : (value) => ref
                            .read(equalizerSettingsProvider.notifier)
                            .setEnabled(value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          EqualizerSettingsPanel(
            settings: settings,
            l10n: l10n,
            onPresetSelected: (preset) =>
                ref.read(equalizerSettingsProvider.notifier).setPreset(preset),
            onBandGainChanged: (index, gain) => ref
                .read(equalizerSettingsProvider.notifier)
                .setBandGain(index, gain),
            onReset: settings.enabled
                ? () => ref.read(equalizerSettingsProvider.notifier).reset()
                : null,
          ),
          const SizedBox(height: 24),
          MobileSettingsSection(
            title: l10n.mseb,
            children: [
              MobileSettingsRow(
                title: l10n.msebEnabled,
                supportingText: l10n.msebSupporting,
                leading: const Icon(M3EIcons.tune),
                trailing: M3ESwitch(
                  value: mseb.enabled,
                  onChanged: settings.enabled
                      ? null
                      : (value) => msebNotifier.setEnabled(value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MsebSettingsPanel(
            settings: mseb,
            l10n: l10n,
            interactive: mseb.enabled && !settings.enabled,
            onPresetSelected: msebNotifier.setPreset,
            onBandChanged: (band, value) =>
                msebNotifier.setBandValue(band, value),
            onReset: msebNotifier.reset,
          ),
          const SizedBox(height: 24),
          panelHeading(l10n.loudnessNormalization),
          const SizedBox(height: 8),
          LoudnessSettingsPanel(
            settings: loudness,
            l10n: l10n,
            onModeChanged: loudnessNotifier.setMode,
            onPreampChanged: loudnessNotifier.setPreampDb,
            onFallbackChanged: loudnessNotifier.setFallbackDb,
            onTargetChanged: loudnessNotifier.setTargetLufs,
          ),
          const SizedBox(height: 24),
          panelHeading(l10n.bassEnhancement),
          const SizedBox(height: 8),
          BassSettingsPanel(
            settings: bass,
            l10n: l10n,
            onEnabledChanged: bassNotifier.setEnabled,
            onIntensityChanged: bassNotifier.setIntensity,
          ),
          const SizedBox(height: 24),
          panelHeading(l10n.spatialAudio),
          const SizedBox(height: 8),
          SpatialSettingsPanel(
            settings: spatial,
            l10n: l10n,
            onStereoWidenEnabledChanged: spatialNotifier.setStereoWidenEnabled,
            onStereoWidenIntensityChanged:
                spatialNotifier.setStereoWidenIntensity,
            onAmbienceEnabledChanged: spatialNotifier.setAmbienceEnabled,
            onAmbienceIntensityChanged: spatialNotifier.setAmbienceIntensity,
            onSurroundEnabledChanged: spatialNotifier.setSurroundEnabled,
            onSurroundIntensityChanged: spatialNotifier.setSurroundIntensity,
          ),
          const SizedBox(height: 24),
          panelHeading(l10n.dynamicsControl),
          const SizedBox(height: 8),
          DynamicsSettingsPanel(
            settings: dynamics,
            l10n: l10n,
            onCompressorEnabledChanged: dynamicsNotifier.setCompressorEnabled,
            onCompressorThresholdChanged:
                dynamicsNotifier.setCompressorThresholdDb,
            onCompressorRatioChanged: dynamicsNotifier.setCompressorRatio,
            onLimiterEnabledChanged: dynamicsNotifier.setLimiterEnabled,
            onLimiterCeilingChanged: dynamicsNotifier.setLimiterCeilingDb,
          ),
          const SizedBox(height: 24),
          MobileSettingsSection(
            title: l10n.gaplessPlayback,
            children: [
              MobileSettingsRow(
                title: l10n.gaplessPlayback,
                supportingText: l10n.gaplessPlaybackSupporting,
                leading: const Icon(M3EIcons.playlist_play),
                trailing: M3ESwitch(
                  value: gapless.enabled,
                  onChanged: (value) => ref
                      .read(gaplessSettingsProvider.notifier)
                      .setEnabled(value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          MobileSettingsSection(
            title: l10n.fadeInOut,
            children: [
              MobileSettingsRow(
                title: l10n.fadeInOut,
                supportingText: l10n.fadeInOutSupporting,
                leading: const Icon(M3EIcons.graphic_eq),
                trailing: M3ESwitch(
                  value: fade.enabled,
                  onChanged: (value) =>
                      ref.read(fadeSettingsProvider.notifier).setEnabled(value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                children: [
                  FadeSettingsSlider(
                    label: l10n.fadeIn,
                    seconds: fade.fadeInSeconds,
                    enabled: fade.enabled,
                    compact: true,
                    onChanged: (value) => ref
                        .read(fadeSettingsProvider.notifier)
                        .setFadeInSeconds(value),
                  ),
                  FadeSettingsSlider(
                    label: l10n.fadeOut,
                    seconds: fade.fadeOutSeconds,
                    enabled: fade.enabled,
                    compact: true,
                    onChanged: (value) => ref
                        .read(fadeSettingsProvider.notifier)
                        .setFadeOutSeconds(value),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
