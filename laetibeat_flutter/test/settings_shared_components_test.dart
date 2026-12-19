import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/widgets/settings/audio_settings_controls.dart';
import 'package:laetibeat/widgets/settings/settings_categories.dart';
import 'package:laetibeat/widgets/settings/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('settings groups share localized category metadata', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('zh'));

    expect(
      SettingsCategory.playerAudio.label(l10n),
      l10n.settingsPlaybackAudio,
    );
    expect(
      SettingsCategory.playerAudio.supportingText(l10n),
      l10n.settingsPlaybackAudioSupporting,
    );
    expect(desktopSettingsGroups.first.title.label(l10n), '用户界面');
    expect(mobileSettingsGroups.first.title.label(l10n), '个性化');

    final desktopCategories = desktopSettingsGroups
        .expand((group) => group.categories)
        .toList();
    final mobileCategories = mobileSettingsGroups
        .expand((group) => group.categories)
        .toList();
    expect(desktopCategories, SettingsCategory.values);
    expect(mobileCategories, SettingsCategory.values);
  });

  test('equalizer labels format gains and frequencies consistently', () {
    expect(formatEqualizerGain(3.2), '+3');
    expect(formatEqualizerGain(0), '0');
    expect(formatEqualizerGain(-4.8), '-5');
    expect(formatEqualizerFrequency(60), '60');
    expect(formatEqualizerFrequency(1000), '1k');
    expect(formatEqualizerFrequency(14000), '14k');
    expect(formatEqualizerFrequency(2500), '2.5k');
  });

  test('loudness dB labels include sign', () {
    expect(formatSignedDb(0), '0 dB');
    expect(formatSignedDb(3), '+3 dB');
    expect(formatSignedDb(-6), '-6 dB');
  });

  test('MSEB values display as signed hundred-scale values', () {
    expect(formatMsebValue(0), '0');
    expect(formatMsebValue(0.5), '+50');
    expect(formatMsebValue(-0.35), '-35');
  });

  test('precise dB labels include one decimal and sign', () {
    expect(formatSignedDbPrecise(0), '0.0 dB');
    expect(formatSignedDbPrecise(-1.5), '-1.5 dB');
    expect(formatSignedDbPrecise(2), '+2.0 dB');
  });
}
