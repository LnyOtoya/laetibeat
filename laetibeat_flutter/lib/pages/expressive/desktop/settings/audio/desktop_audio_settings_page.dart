import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../../features/settings/bass_settings.dart';
import '../../../../../features/settings/dynamics_settings.dart';
import '../../../../../features/settings/equalizer_settings.dart';
import '../../../../../features/settings/fade_settings.dart';
import '../../../../../features/settings/gapless_settings.dart';
import '../../../../../features/settings/loudness_settings.dart';
import '../../../../../features/settings/mseb_settings.dart';
import '../../../../../features/settings/spatial_settings.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../widgets/settings/audio_settings_controls.dart';
import '../../../../../widgets/settings/settings_pane.dart';

/// 桌面端播放器与音频设置。
class DesktopAudioSettingsPage extends ConsumerWidget {
  const DesktopAudioSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final fade = ref.watch(fadeSettingsProvider);
    final fadeNotifier = ref.read(fadeSettingsProvider.notifier);
    final gapless = ref.watch(gaplessSettingsProvider);
    final gaplessNotifier = ref.read(gaplessSettingsProvider.notifier);
    final equalizer = ref.watch(equalizerSettingsProvider);
    final equalizerNotifier = ref.read(equalizerSettingsProvider.notifier);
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

    Widget group(String title, List<Widget> children) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.typeScale.labelMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          ...children,
        ],
      );
    }

    return SettingsPane(
      title: l10n.settingsPlaybackAudio,
      children: <Widget>[
        group(l10n.fadeInOut, <Widget>[
          M3EListItem(
            headline: l10n.fadeInOut,
            supportingText: l10n.fadeInOutToggleSupporting,
            leading: const Icon(M3EIcons.graphic_eq),
            trailing: M3ESwitch(
              value: fade.enabled,
              onChanged: fadeNotifier.setEnabled,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          FadeSettingsSlider(
            label: l10n.fadeIn,
            seconds: fade.fadeInSeconds,
            enabled: fade.enabled,
            onChanged: fadeNotifier.setFadeInSeconds,
          ),
          FadeSettingsSlider(
            label: l10n.fadeOut,
            seconds: fade.fadeOutSeconds,
            enabled: fade.enabled,
            onChanged: fadeNotifier.setFadeOutSeconds,
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.gaplessPlayback, <Widget>[
          M3EListItem(
            headline: l10n.gaplessPlayback,
            supportingText: l10n.gaplessPlaybackSupporting,
            leading: const Icon(M3EIcons.playlist_play),
            trailing: M3ESwitch(
              value: gapless.enabled,
              onChanged: gaplessNotifier.setEnabled,
            ),
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.equalizer, <Widget>[
          M3EListItem(
            headline: l10n.equalizerEnabled,
            supportingText: l10n.equalizerSupporting,
            leading: const Icon(M3EIcons.graphic_eq),
            trailing: M3ESwitch(
              value: equalizer.enabled,
              onChanged: mseb.enabled ? null : equalizerNotifier.setEnabled,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          EqualizerSettingsPanel(
            settings: equalizer,
            l10n: l10n,
            onPresetSelected: equalizerNotifier.setPreset,
            onBandGainChanged: equalizerNotifier.setBandGain,
            onReset: equalizer.enabled ? equalizerNotifier.reset : null,
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.mseb, <Widget>[
          M3EListItem(
            headline: l10n.msebEnabled,
            supportingText: l10n.msebSupporting,
            leading: const Icon(M3EIcons.tune),
            trailing: M3ESwitch(
              value: mseb.enabled,
              onChanged: equalizer.enabled ? null : msebNotifier.setEnabled,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          MsebSettingsPanel(
            settings: mseb,
            l10n: l10n,
            interactive: mseb.enabled && !equalizer.enabled,
            onPresetSelected: msebNotifier.setPreset,
            onBandChanged: (band, value) =>
                msebNotifier.setBandValue(band, value),
            onReset: msebNotifier.reset,
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.loudnessNormalization, <Widget>[
          LoudnessSettingsPanel(
            settings: loudness,
            l10n: l10n,
            onModeChanged: loudnessNotifier.setMode,
            onPreampChanged: loudnessNotifier.setPreampDb,
            onFallbackChanged: loudnessNotifier.setFallbackDb,
            onTargetChanged: loudnessNotifier.setTargetLufs,
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.bassEnhancement, <Widget>[
          BassSettingsPanel(
            settings: bass,
            l10n: l10n,
            onEnabledChanged: bassNotifier.setEnabled,
            onIntensityChanged: bassNotifier.setIntensity,
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.spatialAudio, <Widget>[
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
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.dynamicsControl, <Widget>[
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
        ]),
        SizedBox(height: theme.spacing.lg),
        group(l10n.audioProcessing, <Widget>[
          M3EListItem(
            headline: l10n.audioOutput,
            supportingText: l10n.audioOutputSystemDefault,
            leading: const Icon(M3EIcons.audiotrack),
          ),
        ]),
      ],
    );
  }
}
