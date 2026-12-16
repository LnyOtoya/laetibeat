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
import '../../../../widgets/settings/settings_categories.dart';
import '../../../../widgets/settings/settings_provider.dart';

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
            for (var g = 0; g < mobileSettingsGroups.length; g++) ...[
              if (g > 0) const SizedBox(height: 24),
              MobileSettingsSection(
                title: mobileSettingsGroups[g].title.label(l10n),
                onTap: (index) => _openSettings(
                  context,
                  mobileSettingsGroups[g].categories[index],
                ),
                children: <Widget>[
                  for (final category in mobileSettingsGroups[g].categories)
                    MobileSettingsRow(
                      title: category.label(l10n),
                      supportingText: _supportingText(
                        l10n,
                        category,
                        mode: mode,
                        themeMode: themeMode,
                        colorSource: colorSource,
                        version: version,
                      ),
                      leading: _SettingsLeadingAvatar(
                        category: category,
                        color: _avatarColor(scheme, category),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _supportingText(
    AppLocalizations l10n,
    SettingsCategory category, {
    required AppMode mode,
    required AppThemeMode themeMode,
    required AppColorSource colorSource,
    required String? version,
  }) {
    return switch (category) {
      SettingsCategory.appearance =>
        '${themeModeLabel(l10n, themeMode)} · ${colorSourceLabel(colorSource, l10n)}',
      SettingsCategory.sources => '当前音源：${mode.label}',
      SettingsCategory.about =>
        version == null || version.isEmpty
            ? l10n.settingsAboutSupporting
            : 'Laetibeat $version',
      _ => category.supportingText(l10n),
    };
  }

  Color _avatarColor(M3EColorScheme scheme, SettingsCategory category) {
    return switch (category) {
      SettingsCategory.appearance => scheme.primaryContainer,
      SettingsCategory.playerAudio => scheme.secondaryContainer,
      SettingsCategory.content => scheme.tertiaryContainer,
      SettingsCategory.sources => scheme.primaryContainer,
      SettingsCategory.storage => scheme.surfaceContainerHighest,
      SettingsCategory.about => scheme.secondaryContainer,
    };
  }

  void _openSettings(BuildContext context, SettingsCategory category) {
    switch (category) {
      case SettingsCategory.appearance:
        pushMobileRootPage(
          context,
          const MobileAppearanceSettingsPage(),
          name: MobileRoutes.appearanceSettings,
        );
      case SettingsCategory.playerAudio:
        pushMobileRootPage(
          context,
          const MobileAudioSettingsPage(),
          name: MobileRoutes.audioSettings,
        );
      case SettingsCategory.content:
        pushMobileRootPage(
          context,
          const MobileContentSettingsPage(),
          name: MobileRoutes.contentSettings,
        );
      case SettingsCategory.sources:
        pushMobileRootPage(
          context,
          const MobileSourceSettingsPage(),
          name: MobileRoutes.sourceSettings,
        );
      case SettingsCategory.storage:
        pushMobileRootPage(
          context,
          const MobileStorageSettingsPage(),
          name: MobileRoutes.storageSettings,
        );
      case SettingsCategory.about:
        pushMobileRootPage(
          context,
          const MobileAboutSettingsPage(),
          name: MobileRoutes.aboutSettings,
        );
    }
  }
}

class _SettingsLeadingAvatar extends StatelessWidget {
  const _SettingsLeadingAvatar({required this.category, required this.color});

  final SettingsCategory category;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    final onColor = switch (category) {
      SettingsCategory.appearance ||
      SettingsCategory.sources => scheme.onPrimaryContainer,
      SettingsCategory.playerAudio ||
      SettingsCategory.about => scheme.onSecondaryContainer,
      SettingsCategory.content => scheme.onTertiaryContainer,
      SettingsCategory.storage => scheme.onSurfaceVariant,
    };
    return M3EShapeContainer(
      kind: category.mobileShape,
      width: 40,
      height: 40,
      color: color,
      child: Icon(category.icon, size: 20, color: onColor),
    );
  }
}
