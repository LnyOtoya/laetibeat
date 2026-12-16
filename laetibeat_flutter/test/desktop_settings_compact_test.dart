import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/pages/expressive/desktop/settings/desktop_settings_page.dart';
import 'package:laetibeat/skins/expressive/design/design.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('compact desktop settings switches between list and detail', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    tester.view.physicalSize = const Size(620, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: M3EMaterialApp(
          data: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MaterialYouThemeHost(child: DesktopSettingsPage()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(l10n.settingsTitle), findsOneWidget);
    expect(find.text(l10n.settingsPlaybackAudio), findsOneWidget);
    expect(find.byIcon(M3EIcons.arrow_back), findsNothing);

    await tester.tap(find.text(l10n.settingsPlaybackAudio));
    await tester.pumpAndSettle();

    expect(find.byIcon(M3EIcons.arrow_back), findsOneWidget);
    expect(find.text(l10n.settingsPlaybackAudio), findsOneWidget);

    await tester.tap(find.byIcon(M3EIcons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text(l10n.settingsTitle), findsOneWidget);
    expect(find.byIcon(M3EIcons.arrow_back), findsNothing);
  });
}
