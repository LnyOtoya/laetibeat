import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../../skins/expressive/design/components/navigation/app_page_bar.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../features/settings/equalizer_settings.dart';
import '../../../../../features/settings/fade_settings.dart';
import '../../../../../widgets/settings/audio_settings_controls.dart';
import '../mobile_settings_section.dart';

/// 移动端“播放器与音频”设置页。
///
/// 均衡器由 mpv/FFmpeg 的 equalizer 滤波器实现，频段固定为五段。
class MobileAudioSettingsPage extends ConsumerWidget {
  const MobileAudioSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(equalizerSettingsProvider);
    final fade = ref.watch(fadeSettingsProvider);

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
                  onChanged: (value) => ref
                      .read(equalizerSettingsProvider.notifier)
                      .setEnabled(value),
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
              padding: const EdgeInsets.fromLTRB(8, 20, 8, 16),
              child: Column(
                children: [
                  SizedBox(
                    height: 228,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < settings.gains.length; i++)
                          Expanded(
                            child: EqualizerBandSlider(
                              frequency: settings.frequencies[i],
                              gain: settings.gains[i],
                              enabled: settings.enabled,
                              onChanged: (value) => ref
                                  .read(equalizerSettingsProvider.notifier)
                                  .setBandGain(i, value),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  M3EButton(
                    label: Text(l10n.equalizerReset),
                    style: M3EButtonStyle.tonal,
                    size: M3EButtonSize.sm,
                    shape: M3EButtonShape.round,
                    onPressed: settings.enabled
                        ? () => ref
                              .read(equalizerSettingsProvider.notifier)
                              .reset()
                        : null,
                  ),
                ],
              ),
            ),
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
