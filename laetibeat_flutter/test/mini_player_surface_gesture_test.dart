import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/app_mode.dart';
import 'package:laetibeat/skins/expressive/design/theme/app_theme.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/pages/expressive/mobile/mobile_app.dart';
import 'package:laetibeat/pages/expressive/mobile/mobile_navigation.dart';
import 'package:laetibeat/pages/expressive/mobile/player/mini_player.dart';
import 'package:laetibeat/pages/expressive/mobile/player/mobile_playback_page.dart';
import 'package:laetibeat/pages/expressive/mobile/player/player_surface.dart';
import 'package:laetibeat/pages/expressive/mobile/routes.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlayerNotifier extends PlayerNotifier {
  @override
  PlayerState build() => PlayerState(
    queue: <rust.UiTrack>[
      rust.UiTrack(
        id: 'test-track',
        title: 'Test track',
        artist: 'Test artist',
        album: 'Test album',
        albumArtist: 'Test artist',
        albumId: 'test-album',
        artistId: 'test-artist',
        duration: '1:00',
        durationSeconds: BigInt.from(60),
        path: '',
        source: 'local',
        sourceId: 'local',
      ),
    ],
  );
}

class _FakeAppModeNotifier extends AppModeNotifier {
  @override
  AppMode build() => AppMode.local;
}

Future<SharedPreferences> _pumpMobileShell(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();

  addTearDown(() {
    mobileCurrentRouteName.value = MobileRoutes.home;
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        playerProvider.overrideWith(_FakePlayerNotifier.new),
        appModeProvider.overrideWith(_FakeAppModeNotifier.new),
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackCoverProvider.overrideWith(
          (ref) async => PlaybackCover(
            Uint8List(0),
            const Color(0xFFE91E63),
            isMonochrome: true,
          ),
        ),
      ],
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
        home: const SizedBox.shrink(),
        appBuilder: (BuildContext context, Widget? child) =>
            MobileShell(child: child ?? const SizedBox.shrink()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

void main() {
  testWidgets('a short upward drag on mini player collapses without freezing', (
    WidgetTester tester,
  ) async {
    await _pumpMobileShell(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(MiniPlayer)),
    );
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    await tester.pump();

    expect(find.byType(PlayerSurfacePage), findsOneWidget);
    expect(
      find.byType(MiniPlayer, skipOffstage: false),
      findsOneWidget,
      reason: 'active drag needs the MiniPlayer state to stay mounted',
    );

    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PlayerSurfacePage), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
  });

  testWidgets('an upward drag past threshold expands and can collapse back', (
    WidgetTester tester,
  ) async {
    await _pumpMobileShell(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(MiniPlayer)),
    );
    await gesture.moveBy(const Offset(0, -360));
    await tester.pump();
    await tester.pump();

    expect(find.byType(PlayerSurfacePage), findsOneWidget);
    expect(
      find.byType(MiniPlayer, skipOffstage: false),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PlayerSurfacePage), findsOneWidget);
    expect(find.byType(MobilePlaybackPage), findsOneWidget);
    expect(
      tester.widget<PlayerSurfacePage>(find.byType(PlayerSurfacePage))
          .controller
          .progress,
      1.0,
    );

    final collapseGesture = await tester.startGesture(const Offset(400, 160));
    await collapseGesture.moveBy(const Offset(0, 140));
    await tester.pump();
    await collapseGesture.moveBy(const Offset(0, 140));
    await tester.pump();
    await collapseGesture.moveBy(const Offset(0, 140));
    await tester.pump();
    await collapseGesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PlayerSurfacePage), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
  });
}
