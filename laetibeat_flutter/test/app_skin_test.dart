import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/app.dart';
import 'package:laetibeat/app/skin/app_skin.dart';
import 'package:laetibeat/app/skin/app_skin_provider.dart';
import 'package:laetibeat/app/skin/app_skin_registry.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestSkin implements AppSkin {
  const _TestSkin(this.id);

  @override
  final AppSkinId id;

  @override
  Widget buildRoot(BuildContext context, WidgetRef ref) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text('${id.name}-root'),
    );
  }
}

class _TestSkinRegistry extends AppSkinRegistry {
  const _TestSkinRegistry();

  @override
  AppSkin skinFor(AppSkinId id) => _TestSkin(id);
}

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

  testWidgets(
    'LaetibeatApp renders default expressive root and switches skin',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appSkinRegistryProvider.overrideWithValue(const _TestSkinRegistry()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const LaetibeatApp(),
        ),
      );
      expect(find.text('expressive-root'), findsOneWidget);

      await container.read(appSkinProvider.notifier).setSkin(AppSkinId.spotify);
      await tester.pump();

      expect(find.text('expressive-root'), findsNothing);
      expect(find.text('spotify-root'), findsOneWidget);
    },
  );
}
