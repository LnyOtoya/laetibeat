import 'package:flutter/widgets.dart';

import '../../../../widgets/settings/about_settings.dart';
import '../../../../widgets/settings/appearance_settings.dart';
import '../../../../widgets/settings/content_settings.dart';
import '../../../../widgets/settings/settings_provider.dart';
import 'audio/desktop_audio_settings_page.dart';
import 'sources/desktop_source_settings_page.dart';
import 'storage/desktop_storage_settings_page.dart';

Widget settingsContent(SettingsCategory category) {
  return switch (category) {
    SettingsCategory.appearance => const AppearanceSettings(),
    SettingsCategory.playerAudio => const DesktopAudioSettingsPage(),
    SettingsCategory.content => const ContentSettings(),
    SettingsCategory.sources => const DesktopSourceSettingsPage(),
    SettingsCategory.storage => const DesktopStorageSettingsPage(),
    SettingsCategory.about => const AboutSettings(),
  };
}
