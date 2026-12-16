import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/skins/expressive/design/theme/material_you_color.dart';
import 'package:laetibeat/features/settings/appearance_color_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('color source and theme intensity persist', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(appColorSourceProvider), AppColorSource.system);
    expect(
      container.read(appThemeIntensityProvider),
      AppThemeIntensity.standard,
    );
    expect(container.read(amoledThemeProvider), isFalse);

    await container
        .read(appColorSourceProvider.notifier)
        .select(AppColorSource.albumArt);
    await container
        .read(appThemeIntensityProvider.notifier)
        .select(AppThemeIntensity.vivid);
    await container.read(amoledThemeProvider.notifier).setEnabled(true);

    expect(container.read(appColorSourceProvider), AppColorSource.albumArt);
    expect(container.read(appThemeIntensityProvider), AppThemeIntensity.vivid);
    expect(container.read(amoledThemeProvider), isTrue);
    expect(prefs.getString(kAppColorSourceKey), 'albumArt');
    expect(prefs.getString(kAppThemeIntensityKey), 'vivid');
    expect(prefs.getBool(kAppAmoledThemeKey), isTrue);
  });

  test('theme intensity maps to contrast and chroma multipliers', () {
    expect(AppThemeIntensity.standard.contrastLevel, 0.0);
    expect(AppThemeIntensity.standard.chromaMultiplier, 1.0);
    expect(AppThemeIntensity.medium.contrastLevel, 0.12);
    expect(AppThemeIntensity.medium.chromaMultiplier, 1.12);
    expect(AppThemeIntensity.vivid.contrastLevel, 0.22);
    expect(AppThemeIntensity.vivid.chromaMultiplier, 1.25);
  });

  test('artwork seed selects monochrome, vibrant, or tonal spot', () {
    expect(
      MaterialYouColorScheme.artworkVariantForSeed(const Color(0xFF777777)),
      AppColorVariant.monochrome,
    );
    expect(
      MaterialYouColorScheme.artworkVariantForSeed(const Color(0xFFFF1744)),
      AppColorVariant.vibrant,
    );
  });
}
