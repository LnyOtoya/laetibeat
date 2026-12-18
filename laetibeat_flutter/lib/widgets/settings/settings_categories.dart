import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../l10n/generated/app_localizations.dart';
import 'settings_provider.dart';

/// 设置分类的共享展示信息。
///
/// 桌面端侧栏与移动端设置首页都从这里读取图标、标题和说明，避免新增或
/// 调整设置分类时两边漏改。
extension SettingsCategoryPresentation on SettingsCategory {
  IconData get icon => switch (this) {
    SettingsCategory.appearance => M3EIcons.palette,
    SettingsCategory.playerAudio => M3EIcons.equalizer,
    SettingsCategory.content => M3EIcons.library_music,
    SettingsCategory.sources => M3EIcons.cloud,
    SettingsCategory.storage => M3EIcons.storage,
    SettingsCategory.about => M3EIcons.info,
  };

  M3EShapeKind get mobileShape => switch (this) {
    SettingsCategory.appearance => M3EShapeKind.cookie4Sided,
    SettingsCategory.playerAudio => M3EShapeKind.cookie12Sided,
    SettingsCategory.content => M3EShapeKind.square,
    SettingsCategory.sources => M3EShapeKind.cookie6Sided,
    SettingsCategory.storage => M3EShapeKind.square,
    SettingsCategory.about => M3EShapeKind.circle,
  };

  String label(AppLocalizations l10n) => switch (this) {
    SettingsCategory.appearance => l10n.settingsAppearance,
    SettingsCategory.playerAudio => l10n.settingsPlaybackAudio,
    SettingsCategory.content => l10n.settingsContent,
    SettingsCategory.sources => l10n.settingsSourcesAccounts,
    SettingsCategory.storage => l10n.settingsStorage,
    SettingsCategory.about => l10n.settingsAbout,
  };

  String supportingText(AppLocalizations l10n) => switch (this) {
    SettingsCategory.appearance => l10n.settingsAppearanceSupporting,
    SettingsCategory.playerAudio => l10n.settingsPlaybackAudioSupporting,
    SettingsCategory.content => l10n.settingsContentSupporting,
    SettingsCategory.sources => l10n.settingsSourcesAccountsSupporting,
    SettingsCategory.storage => l10n.settingsStorageSupporting,
    SettingsCategory.about => l10n.settingsAboutSupporting,
  };
}

/// 设置分组标题，桌面端与移动端各自保留自己的分组命名。
enum SettingsGroupTitle {
  interface,
  playerContent,
  personalization,
  playback,
  dataAccounts,
  systemAbout,
  system,
}

extension SettingsGroupTitlePresentation on SettingsGroupTitle {
  String label(AppLocalizations l10n) => switch (this) {
    SettingsGroupTitle.interface => l10n.settingsGroupInterface,
    SettingsGroupTitle.playerContent => l10n.settingsGroupPlayerContent,
    SettingsGroupTitle.personalization => l10n.settingsGroupPersonalization,
    SettingsGroupTitle.playback => l10n.settingsGroupPlayback,
    SettingsGroupTitle.dataAccounts => l10n.settingsGroupDataAccounts,
    SettingsGroupTitle.systemAbout => l10n.settingsGroupSystemAbout,
    SettingsGroupTitle.system => l10n.settingsGroupSystem,
  };
}

class SettingsCategoryGroup {
  const SettingsCategoryGroup(this.title, this.categories);

  final SettingsGroupTitle title;
  final List<SettingsCategory> categories;
}

const List<SettingsCategoryGroup> desktopSettingsGroups =
    <SettingsCategoryGroup>[
      SettingsCategoryGroup(SettingsGroupTitle.interface, <SettingsCategory>[
        SettingsCategory.appearance,
      ]),
      SettingsCategoryGroup(
        SettingsGroupTitle.playerContent,
        <SettingsCategory>[
          SettingsCategory.playerAudio,
          SettingsCategory.content,
        ],
      ),
      SettingsCategoryGroup(SettingsGroupTitle.dataAccounts, <SettingsCategory>[
        SettingsCategory.sources,
        SettingsCategory.storage,
      ]),
      SettingsCategoryGroup(SettingsGroupTitle.systemAbout, <SettingsCategory>[
        SettingsCategory.about,
      ]),
    ];

const List<SettingsCategoryGroup> mobileSettingsGroups =
    <SettingsCategoryGroup>[
      SettingsCategoryGroup(
        SettingsGroupTitle.personalization,
        <SettingsCategory>[SettingsCategory.appearance],
      ),
      SettingsCategoryGroup(SettingsGroupTitle.playback, <SettingsCategory>[
        SettingsCategory.playerAudio,
        SettingsCategory.content,
      ]),
      SettingsCategoryGroup(SettingsGroupTitle.dataAccounts, <SettingsCategory>[
        SettingsCategory.sources,
        SettingsCategory.storage,
      ]),
      SettingsCategoryGroup(SettingsGroupTitle.system, <SettingsCategory>[
        SettingsCategory.about,
      ]),
    ];

String settingsCategoryLabel(AppLocalizations l10n, SettingsCategory category) {
  return category.label(l10n);
}
