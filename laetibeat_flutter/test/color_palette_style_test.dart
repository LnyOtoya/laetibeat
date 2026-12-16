import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/skins/expressive/design/theme/material_you_color.dart';
import 'package:laetibeat/skins/expressive/design/theme/color_palette_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('palette preference defaults safely and persists selections', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kColorPaletteStyleKey: 'not-a-real-style',
    });
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);

    expect(
      container.read(colorPaletteStyleProvider),
      AppColorPaletteStyle.system,
    );

    await container
        .read(colorPaletteStyleProvider.notifier)
        .setStyle(AppColorPaletteStyle.fruitSalad);
    expect(
      preferences.getString(kColorPaletteStyleKey),
      AppColorPaletteStyle.fruitSalad.name,
    );
  });

  test('all palette variants generate schemes from the same seed', () {
    final schemes = AppColorVariant.values
        .map(
          (variant) => MaterialYouColorScheme.fromSeed(
            const Color(0xFF4C5C78),
            variant: variant,
          ),
        )
        .toList();

    expect(schemes, hasLength(9));
    expect(
      schemes.map((scheme) => scheme.primary.toARGB32()).toSet(),
      hasLength(greaterThan(1)),
    );
    expect(
      AppColorPaletteStyle.values.where(
        (style) => style != AppColorPaletteStyle.system,
      ),
      hasLength(9),
    );
  });
}
