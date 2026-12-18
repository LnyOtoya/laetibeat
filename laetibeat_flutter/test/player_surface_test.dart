import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/app_mode.dart';
import 'package:laetibeat/skins/expressive/design/theme/app_theme.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/pages/expressive/mobile/mobile_app.dart';
import 'package:laetibeat/pages/expressive/mobile/mobile_navigation.dart';
import 'package:laetibeat/pages/expressive/mobile/player/mobile_playback_page.dart';
import 'package:laetibeat/pages/expressive/mobile/player/mini_player.dart';
import 'package:laetibeat/pages/expressive/mobile/player/player_surface.dart';
import 'package:laetibeat/pages/expressive/mobile/routes.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/widgets/player/playback_panel.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/widgets/player/queue_panel.dart';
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

void main() {
  testWidgets('closing the queue never pushes the player below full screen', (
    WidgetTester tester,
  ) async {
    final controller = PlayerSurfaceController(vsync: const TestVSync());
    addTearDown(controller.dispose);

    await controller.openQueue(reduceMotion: true);
    expect(controller.queueProgress, 1);

    double minProgress = 2;
    controller.addListener(() {
      minProgress = math.min(minProgress, controller.progress);
    });

    final closeFuture = controller.closeQueue();
    for (int i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await closeFuture;

    expect(minProgress, greaterThanOrEqualTo(1.0));
  });

  testWidgets('dragging mini player opens the continuous player surface', (
    WidgetTester tester,
  ) async {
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

    final Rect miniRect = tester.getRect(find.byType(MiniPlayer));
    final double navTop = tester.getTopLeft(find.byType(M3ENavigationBar)).dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(MiniPlayer)),
    );
    await gesture.moveBy(const Offset(0, -360));
    await tester.pump();
    await tester.pump();
    final headerFinder = find.byKey(
      const ValueKey<String>('player_surface_mini_header'),
    );
    expect(headerFinder, findsOneWidget);
    expect(tester.getTopLeft(headerFinder).dy, lessThan(miniRect.top));
    final Rect sheetRect = tester.getRect(
      find.byKey(const ValueKey<String>('player_surface_sheet')),
    );
    expect(sheetRect.top, lessThan(miniRect.top));
    expect(sheetRect.bottom, greaterThan(miniRect.bottom));
    expect(tester.getTopLeft(find.byType(M3ENavigationBar)).dy, navTop);

    final Opacity miniOpacity = tester.widget<Opacity>(
      find.byKey(const ValueKey<String>('player_surface_mini_opacity')),
    );
    final Opacity fullOpacity = tester.widget<Opacity>(
      find.byKey(const ValueKey<String>('player_surface_full_opacity')),
    );
    expect(miniOpacity.opacity, greaterThan(0));
    expect(miniOpacity.opacity, lessThan(1));
    expect(fullOpacity.opacity, greaterThan(0.5));
    expect(fullOpacity.opacity, lessThan(1));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(PlayerSurfacePage), findsOneWidget);
    expect(find.byType(MobilePlaybackPage), findsOneWidget);
    expect(
      tester
          .widget<Opacity>(
            find.byKey(const ValueKey<String>('player_surface_mini_opacity')),
          )
          .opacity,
      0,
    );
    expect(
      tester
          .widget<Opacity>(
            find.byKey(const ValueKey<String>('player_surface_full_opacity')),
          )
          .opacity,
      1,
    );

    final M3EColorScheme accentScheme = M3ETheme.of(
      tester.element(find.byType(PlaybackPanel)),
    ).colorScheme;
    expect(accentScheme.surface, accentScheme.onPrimary);
    expect(accentScheme.onSurface, accentScheme.primary);
    // Monochrome artwork must use Rhythm's neutral canvas, never pure black.
    expect(accentScheme.surface, const Color(0xFFE5E5E5));
    expect(accentScheme.onSurface, const Color(0xFF000000));

    final navClipFinder = find.byKey(
      const ValueKey<String>('mobile_shell_nav_cover_clip'),
    );
    final ClipRect navClip = tester.widget<ClipRect>(navClipFinder);
    final Size navClipSize = tester.getSize(navClipFinder);
    expect(navClip.clipper!.getClip(navClipSize).top, navClipSize.height);

    await tester.tap(find.byKey(const ValueKey<String>('player_queue_button')));
    await tester.pumpAndSettle();
    expect(find.byType(QueuePanel), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('queue_title')), findsOneWidget);

    // 点击队列面板上方的遮罩关闭队列。
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(find.byType(QueuePanel), findsNothing);

    final collapseGesture = await tester.startGesture(const Offset(400, 160));
    await collapseGesture.moveBy(const Offset(0, 140));
    await tester.pump();
    await collapseGesture.moveBy(const Offset(0, 140));
    await tester.pump();
    await collapseGesture.moveBy(const Offset(0, 140));
    await tester.pump();
    await collapseGesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(PlayerSurfacePage), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
  },skip: true,);
   // TODO: 暂时跳过测试，之后逐步恢复
}
