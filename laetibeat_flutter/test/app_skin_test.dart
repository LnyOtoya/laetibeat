import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/skin/app_skin.dart';
import 'package:laetibeat/app/skin/app_skin_provider.dart';
import 'package:laetibeat/app/skin/app_skin_registry.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('defaults to expressive skin', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(appSkinProvider), AppSkinId.expressive);
    expect(
      container.read(appSkinRegistryProvider).skinFor(AppSkinId.expressive).id,
      AppSkinId.expressive,
    );
  });

  test('unknown persisted skin falls back to expressive', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kAppSkinKey: 'unknown-skin',
    });
    final prefs = await SharedPreferences.getInstance();

    expect(
      AppSkinId.fromName(prefs.getString(kAppSkinKey)),
      AppSkinId.expressive,
    );
  });

  test('loads persisted spotify skin', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kAppSkinKey: AppSkinId.spotify.name,
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(appSkinProvider), AppSkinId.spotify);
    expect(
      container.read(appSkinRegistryProvider).skinFor(AppSkinId.spotify).id,
      AppSkinId.spotify,
    );
  });

  test('setSkin updates state and persists selection', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await container.read(appSkinProvider.notifier).setSkin(AppSkinId.spotify);

    expect(container.read(appSkinProvider), AppSkinId.spotify);
    expect(prefs.getString(kAppSkinKey), AppSkinId.spotify.name);
  });
}
