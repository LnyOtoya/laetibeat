import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../skins/expressive/design/components/navigation/app_page_bar.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../features/settings/app_info_provider.dart';
import '../../../../features/settings/appearance_color_settings.dart';
import '../../../../features/settings/theme_mode.dart';
import '../mobile_navigation.dart';
import '../routes.dart';
import 'about/mobile_about_settings_page.dart';
import 'appearance/mobile_appearance_settings_page.dart';
import 'audio/mobile_audio_settings_page.dart';
import 'content/mobile_content_settings_page.dart';
import 'mobile_settings_section.dart';
import 'sources/mobile_source_settings_page.dart';
import 'storage/mobile_storage_settings_page.dart';
import '../../../../widgets/settings/appearance_color_pickers.dart';

/// 移动端设置页面。
class MobileSettingsPage extends ConsumerWidget {
  const MobileSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final themeMode = ref.watch(appThemeModeProvider);
    final colorSource = ref.watch(appColorSourceProvider);
    final mode = ref.watch(appModeProvider);
    final version = ref.watch(appVersionLabelProvider).value;
    final themeModeLabel = _themeModeLabel(l10n, themeMode);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(
        title: l10n.settingsTitle,
        backgroundColor: scheme.surface,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            MobileSettingsSection(
              title: '个性化',
              onTap: (index) => _openSettings(context, index),
              children: <Widget>[
                MobileSettingsRow(
                  title: l10n.settingsAppearance,
                  supportingText:
                      '$themeModeLabel · ${colorSourceLabel(colorSource, l10n)}',
                  leading: _SettingsLeadingAvatar(
                    icon: M3EIcons.palette,
                    kind: M3EShapeKind.cookie4Sided,
                    color: scheme.primaryContainer,
                    onColor: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            MobileSettingsSection(
              title: '播放',
              onTap: (index) => _openSettings(context, index + 1),
              children: <Widget>[
                MobileSettingsRow(
                  title: l10n.settingsPlaybackAudio,
                  supportingText: l10n.settingsPlaybackAudioSupporting,
                  leading: _SettingsLeadingAvatar(
                    icon: M3EIcons.graphic_eq,
                    kind: M3EShapeKind.cookie12Sided,
                    color: scheme.secondaryContainer,
                    onColor: scheme.onSecondaryContainer,
                  ),
                ),
                MobileSettingsRow(
                  title: l10n.settingsContent,
                  supportingText: l10n.settingsContentSupporting,
                  leading: _SettingsLeadingAvatar(
                    icon: M3EIcons.library_music,
                    kind: M3EShapeKind.square,
                    color: scheme.tertiaryContainer,
                    onColor: scheme.onTertiaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            MobileSettingsSection(
              title: '数据与账号',
              onTap: (index) => _openSettings(context, index + 3),
              children: <Widget>[
                MobileSettingsRow(
                  title: l10n.settingsSourcesAccounts,
                  supportingText: '当前音源：${mode.label}',
                  leading: _SettingsLeadingAvatar(
                    icon: M3EIcons.cloud,
                    kind: M3EShapeKind.cookie6Sided,
                    color: scheme.primaryContainer,
                    onColor: scheme.onPrimaryContainer,
                  ),
                ),
                MobileSettingsRow(
                  title: l10n.settingsStorage,
                  supportingText: l10n.settingsStorageSupporting,
                  leading: _SettingsLeadingAvatar(
                    icon: M3EIcons.storage,
                    kind: M3EShapeKind.square,
                    color: scheme.surfaceContainerHighest,
                    onColor: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            MobileSettingsSection(
              title: '系统',
              onTap: (_) => _openSettings(context, 5),
              children: <Widget>[
                MobileSettingsRow(
                  title: l10n.settingsAbout,
                  supportingText: version == null || version.isEmpty
                      ? l10n.settingsAboutSupporting
                      : 'Laetibeat $version',
                  leading: _SettingsLeadingAvatar(
                    icon: M3EIcons.info,
                    kind: M3EShapeKind.circle,
                    color: scheme.secondaryContainer,
                    onColor: scheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openSettings(BuildContext context, int index) {
    switch (index) {
      case 0:
        pushMobileRootPage(
          context,
          const MobileAppearanceSettingsPage(),
          name: MobileRoutes.appearanceSettings,
        );
      case 1:
        pushMobileRootPage(
          context,
          const MobileAudioSettingsPage(),
          name: MobileRoutes.audioSettings,
        );
      case 2:
        pushMobileRootPage(
          context,
          const MobileContentSettingsPage(),
          name: MobileRoutes.contentSettings,
        );
      case 3:
        pushMobileRootPage(
          context,
          const MobileSourceSettingsPage(),
          name: MobileRoutes.sourceSettings,
        );
      case 4:
        pushMobileRootPage(
          context,
          const MobileStorageSettingsPage(),
          name: MobileRoutes.storageSettings,
        );
      case 5:
        pushMobileRootPage(
          context,
          const MobileAboutSettingsPage(),
          name: MobileRoutes.aboutSettings,
        );
      default:
        break;
    }
  }

  static String _themeModeLabel(AppLocalizations l10n, AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.light => l10n.themeLight,
      AppThemeMode.dark => l10n.themeDark,
      AppThemeMode.system => l10n.themeSystem,
    };
  }
}

class _SettingsLeadingAvatar extends StatelessWidget {
  const _SettingsLeadingAvatar({
    required this.icon,
    required this.kind,
    required this.color,
    required this.onColor,
  });

  final IconData icon;
  final M3EShapeKind kind;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return M3EShapeContainer(
      kind: kind,
      width: 40,
      height: 40,
      color: color,
      child: Icon(icon, size: 20, color: onColor),
    );
  }
}
