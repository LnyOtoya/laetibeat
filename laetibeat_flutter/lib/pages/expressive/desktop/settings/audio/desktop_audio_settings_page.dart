import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../../features/settings/fade_settings.dart';
import '../../../../../widgets/settings/settings_pane.dart';

/// 桌面端播放器与音频设置。
class DesktopAudioSettingsPage extends ConsumerWidget {
  const DesktopAudioSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final fade = ref.watch(fadeSettingsProvider);
    final fadeNotifier = ref.read(fadeSettingsProvider.notifier);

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

    Widget slider({
      required String label,
      required double value,
      required ValueChanged<double> onChanged,
    }) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: theme.spacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(label, style: theme.typeScale.bodyMedium)),
                Text(
                  '${value.toStringAsFixed(1)} s',
                  style: theme.typeScale.labelMedium.copyWith(
                    color: fade.enabled
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            M3ESlider(
              value: value,
              min: 0,
              max: kFadeMaxSeconds,
              divisions: 20,
              size: M3ESliderSize.s,
              enabled: fade.enabled,
              onChanged: fade.enabled ? onChanged : null,
            ),
          ],
        ),
      );
    }

    return SettingsPane(
      title: '播放器与音频',
      children: <Widget>[
        group('淡入淡出', <Widget>[
          M3EListItem(
            headline: '启用淡入淡出',
            supportingText: '切歌和暂停时平滑调整音量',
            leading: const Icon(M3EIcons.graphic_eq),
            trailing: M3ESwitch(
              value: fade.enabled,
              onChanged: fadeNotifier.setEnabled,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          slider(
            label: '淡入',
            value: fade.fadeInSeconds,
            onChanged: fadeNotifier.setFadeInSeconds,
          ),
          slider(
            label: '淡出',
            value: fade.fadeOutSeconds,
            onChanged: fadeNotifier.setFadeOutSeconds,
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group('音频处理', <Widget>[
          M3EListItem(
            headline: '均衡器',
            supportingText: '桌面端当前音频后端暂不支持均衡器',
            leading: const Icon(M3EIcons.equalizer),
          ),
          SizedBox(height: theme.spacing.sm),
          M3EListItem(
            headline: '音频输出',
            supportingText: '使用系统默认输出设备',
            leading: const Icon(M3EIcons.audiotrack),
          ),
        ]),
      ],
    );
  }
}
