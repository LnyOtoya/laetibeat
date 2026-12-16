import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/app_destination.dart';
import 'package:laetibeat/app/app_mode.dart';
import 'package:laetibeat/skins/expressive/design/design.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/pages/expressive/mobile/mobile_app.dart';
import 'package:laetibeat/pages/expressive/mobile/mobile_navigation.dart';
import 'package:laetibeat/pages/expressive/mobile/routes.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlayerNotifier extends PlayerNotifier {
  @override
  PlayerState build() => const PlayerState();
}

class _ShellDestinationPage extends ConsumerWidget {
  const _ShellDestinationPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Text(ref.watch(mobileSelectedDestinationProvider).name),
      ),
    );
  }
}

void main() {
  testWidgets('mobile tabs and landing route follow AppMode', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{kAppModeKey: 'qq'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playerProvider.overrideWith(_FakePlayerNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => mobileCurrentRouteName.value = MobileRoutes.home);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: M3EMaterialApp(
          data: AppTheme.light(),
          locale: const Locale('zh'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorKey: mobileRootNavigatorKey,
          navigatorObservers: <NavigatorObserver>[mobileNavigatorObserver],
          home: const _ShellDestinationPage(),
          appBuilder: (BuildContext context, Widget? child) =>
              MobileShell(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // QQ mode: 首页 / 搜索 / 媒体库
    expect(find.byIcon(M3EIcons.home), findsOneWidget);
    expect(find.byIcon(M3EIcons.search), findsOneWidget);
    expect(find.byIcon(M3EIcons.explore), findsNothing);
    expect(find.byIcon(M3EIcons.music_note), findsOneWidget);
    expect(find.byIcon(M3EIcons.bar_chart), findsNothing);
    expect(find.text(AppDestination.home.name), findsOneWidget);

    await container.read(appModeProvider.notifier).setMode(AppMode.local);
    await tester.pumpAndSettle();

    // Local mode 同样保留首页 / 搜索 / 媒体库，并保留当前首页。
    expect(find.byIcon(M3EIcons.home), findsOneWidget);
    expect(find.byIcon(M3EIcons.search), findsOneWidget);
    expect(find.byIcon(M3EIcons.explore), findsNothing);
    expect(find.byIcon(M3EIcons.music_note), findsOneWidget);
    expect(find.byIcon(M3EIcons.bar_chart), findsNothing);
    expect(find.text(AppDestination.home.name), findsOneWidget);
  });
}
