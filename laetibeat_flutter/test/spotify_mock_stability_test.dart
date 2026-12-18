import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/services/window_service.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/features/settings/spotify_preview_settings.dart';
import 'package:laetibeat/pages/spotify/desktop/mock/mock_shell.dart';
import 'package:laetibeat/pages/spotify/desktop/mock/mock_widgets.dart';
import 'package:laetibeat/skins/spotify/design/theme/spotify_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<Size> _sizes = <Size>[
  Size(1600, 900),
  Size(1280, 800),
  Size(1100, 700),
  Size(980, 700),
  Size(860, 700),
];

const ValueKey<String> _mainKey = ValueKey<String>('spotify-mock-main-panel');
const ValueKey<String> _rightKey = ValueKey<String>('spotify-mock-right-panel');
const ValueKey<String> _libraryKey = ValueKey<String>(
  'spotify-mock-library-panel',
);
const ValueKey<String> _leftResizerKey = ValueKey<String>(
  'spotify-mock-resizer-left',
);
const ValueKey<String> _rightResizerKey = ValueKey<String>(
  'spotify-mock-resizer-right',
);

Finder get _main => find.byKey(_mainKey);
Finder get _right => find.byKey(_rightKey);
Finder get _library => find.byKey(_libraryKey);
Finder get _leftResizer => find.byKey(_leftResizerKey);
Finder get _rightResizer => find.byKey(_rightResizerKey);

Future<ProviderContainer> _pumpShell(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{
    kSpotifyMockPreviewKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      windowServiceProvider.overrideWithValue(const NoopWindowService()),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: SpotifyTheme.data,
        darkTheme: SpotifyTheme.data,
        themeMode: ThemeMode.dark,
        home: const MockSpotifyShell(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

List<String> _drainErrors(WidgetTester tester) {
  final errors = <String>[];
  for (
    Object? error = tester.takeException();
    error != null;
    error = tester.takeException()
  ) {
    errors.add(error.toString());
  }
  return errors;
}

void _expectNoErrors(WidgetTester tester, String label) {
  final errors = _drainErrors(tester);
  expect(errors, isEmpty, reason: '$label:\n${errors.join('\n---\n')}');
}

Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}

Future<void> _dragPanel(WidgetTester tester, Finder panel, double dy) async {
  await tester.drag(panel, Offset(0, dy));
  await tester.pumpAndSettle();
}

Future<void> _searchFor(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField).first, query);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('后退'));
  await tester.pumpAndSettle();
}

void main() {
  for (final size in _sizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('mock shell pages and panels stable at $label', (
      WidgetTester tester,
    ) async {
      await _pumpShell(tester, size);
      _expectNoErrors(tester, 'home');

      // Home: scroll every shelf into view.
      for (var i = 0; i < 6; i++) {
        await _dragPanel(tester, _main, -500);
        _expectNoErrors(tester, 'home scroll $i');
      }
      for (var i = 0; i < 4; i++) {
        await _dragPanel(tester, _main, 500);
      }

      // Right panel: now playing and queue, scrolled through.
      expect(_right, findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await _dragPanel(tester, _right, -400);
        _expectNoErrors(tester, 'now playing scroll $i');
      }
      await tester.tap(find.byIcon(Icons.queue_music));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'queue panel');
      for (var i = 0; i < 3; i++) {
        await _dragPanel(tester, _right, -300);
        _expectNoErrors(tester, 'queue scroll $i');
      }
      await tester.tap(find.byIcon(Icons.now_widgets_outlined));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'back to now playing');

      // Close and reopen the right panel from the player bar.
      await tester.tap(find.byTooltip('关闭').first);
      await tester.pumpAndSettle();
      expect(_right, findsNothing);
      await tester.tap(find.byIcon(Icons.now_widgets_outlined));
      await tester.pumpAndSettle();
      expect(_right, findsOneWidget);
      _expectNoErrors(tester, 'reopen now playing');

      // Search results and category filter chips.
      await _searchFor(tester, 'artist');
      _expectNoErrors(tester, 'search results');
      for (final chip in <String>['单曲', '歌单', '艺术家', '全部']) {
        await tester.tap(find.text(chip).first);
        await tester.pumpAndSettle();
        _expectNoErrors(tester, 'search filter $chip');
      }

      // Browse view.
      await _searchFor(tester, '');
      _expectNoErrors(tester, 'search browse');
      for (var i = 0; i < 3; i++) {
        await _dragPanel(tester, _main, -400);
        _expectNoErrors(tester, 'browse scroll $i');
      }
      await tester.drag(_main, const Offset(0, 1200));
      await tester.pumpAndSettle();

      // Browse tile -> mood detail.
      await tester.tap(
        find.descendant(of: _main, matching: find.text('流行')).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: _main, matching: find.text('流行 热门')),
        findsOneWidget,
      );
      _expectNoErrors(tester, 'mood detail');
      for (var i = 0; i < 3; i++) {
        await _dragPanel(tester, _main, -400);
        _expectNoErrors(tester, 'mood scroll $i');
      }
      await _back(tester);

      // Album detail.
      await _searchFor(tester, 'album');
      final albumArtwork = find
          .descendant(of: _main, matching: find.byType(MockArtwork))
          .first;
      await tester.tap(albumArtwork);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: _main, matching: find.text('专辑')),
        findsWidgets,
      );
      _expectNoErrors(tester, 'album detail');
      for (var i = 0; i < 3; i++) {
        await _dragPanel(tester, _main, -400);
        _expectNoErrors(tester, 'album scroll $i');
      }
      await _back(tester);

      // Artist detail.
      await _searchFor(tester, 'artist');
      final artistArtwork = find
          .descendant(of: _main, matching: find.byType(MockArtwork))
          .first;
      await tester.tap(artistArtwork);
      await tester.pumpAndSettle();
      expect(find.text('热门歌曲'), findsOneWidget);
      _expectNoErrors(tester, 'artist detail');
      for (var i = 0; i < 3; i++) {
        await _dragPanel(tester, _main, -400);
        _expectNoErrors(tester, 'artist scroll $i');
      }
      await _back(tester);

      // Settings: scroll to the bottom and open the shortcuts dialog.
      await tester.tap(find.byTooltip('账号'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('设置').last);
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'settings');
      for (var i = 0; i < 8; i++) {
        await _dragPanel(tester, _main, -500);
        _expectNoErrors(tester, 'settings scroll $i');
        if (find.text('键盘快捷键').evaluate().isNotEmpty) break;
      }
      expect(find.text('键盘快捷键'), findsOneWidget);
      await tester.ensureVisible(find.text('键盘快捷键'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('键盘快捷键'));
      await tester.pumpAndSettle();
      expect(find.text('键盘快捷键'), findsNWidgets(2));
      _expectNoErrors(tester, 'shortcuts dialog');
      await tester.tap(find.byTooltip('关闭').last);
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'close shortcuts dialog');
      await _back(tester);

      // Fullscreen and lyrics.
      if (find.byIcon(Icons.fullscreen).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(Icons.fullscreen));
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      }
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'fullscreen');
      await tester.tap(find.byTooltip('显示歌词'));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'fullscreen lyrics');
      await tester.tap(find.byTooltip('退出全屏'));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'exit fullscreen');
    });

    testWidgets('mock shell sidebar drag and fit stable at $label', (
      WidgetTester tester,
    ) async {
      await _pumpShell(tester, size);
      _expectNoErrors(tester, 'home');

      final initiallyCollapsed = size.width <= 1100;
      expect(
        tester.getSize(_library).width,
        closeTo(initiallyCollapsed ? 72 : 280, .1),
      );

      Future<void> resizeRightToMaxAndMin() async {
        if (_rightResizer.evaluate().isEmpty) return;
        await tester.drag(_rightResizer, const Offset(-400, 0));
        await tester.pumpAndSettle();
        _expectNoErrors(tester, 'right resize max');
        expect(tester.getSize(_right).width, inInclusiveRange(280, 420.1));

        final maxWidth = tester.getSize(_right).width;
        await tester.drag(_rightResizer, Offset(maxWidth - 280, 0));
        await tester.pumpAndSettle();
        _expectNoErrors(tester, 'right resize min');
        expect(tester.getSize(_right).width, closeTo(280, .1));

        // Dragging further right collapses the right panel.
        await tester.drag(_rightResizer, const Offset(400, 0));
        await tester.pumpAndSettle();
        _expectNoErrors(tester, 'right collapse via drag');
        expect(_right, findsNothing);
        await tester.tap(find.byIcon(Icons.now_widgets_outlined));
        await tester.pumpAndSettle();
        expect(_right, findsOneWidget);
        _expectNoErrors(tester, 'reopen right panel');
      }

      if (initiallyCollapsed) {
        // Collapsed sidebar leaves room for both main and Now Playing, and
        // the right panel can be resized to its bounds.
        expect(_right, findsOneWidget);
        expect(_leftResizer, findsOneWidget);
        await resizeRightToMaxAndMin();

        await tester.tap(find.byTooltip('展开音乐库'));
        await tester.pumpAndSettle();
        _expectNoErrors(tester, 'expand library');
      }

      expect(_leftResizer, findsOneWidget);
      expect(tester.getSize(_library).width, closeTo(280, .1));

      // Drag left to its maximum width.
      await tester.drag(_leftResizer, const Offset(600, 0));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'left resize max');
      expect(tester.getSize(_library).width, inInclusiveRange(280, 400.1));
      expect(tester.getSize(_main).width, greaterThanOrEqualTo(400));

      // Drag left below the collapse threshold.
      await tester.drag(_leftResizer, const Offset(-600, 0));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 'left collapse via drag');
      expect(tester.getSize(_library).width, closeTo(72, .1));
      expect(_leftResizer, findsOneWidget);

      // Collapsed library leaves room for the right panel; resize it.
      expect(_right, findsOneWidget);
      await resizeRightToMaxAndMin();

      // Expand again and verify the main view keeps its minimum width.
      await tester.tap(find.byTooltip('展开音乐库'));
      await tester.pumpAndSettle();
      _expectNoErrors(tester, 're-expand library');
      expect(tester.getSize(_library).width, closeTo(280, .1));
      expect(tester.getSize(_main).width, greaterThanOrEqualTo(400));
      if (size.width <= 980) {
        expect(_right, findsNothing);
        await tester.tap(find.text('你的音乐库'));
        await tester.pumpAndSettle();
        _expectNoErrors(tester, 'collapse library via header');
        expect(_right, findsOneWidget);
      }
    });
  }

  testWidgets('mock shell survives continuous window resizing', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(1600, 900));
    expect(tester.getSize(_library).width, closeTo(280, .1));
    expect(_right, findsOneWidget);
    _expectNoErrors(tester, '1600x900');

    const sequence = <Size>[
      Size(1280, 800),
      Size(1100, 700),
      Size(980, 700),
      Size(860, 700),
      Size(980, 700),
      Size(1280, 800),
      Size(1600, 900),
    ];
    for (final size in sequence) {
      await _resize(tester, size);
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      _expectNoErrors(tester, label);
      expect(tester.getSize(_main).width, greaterThanOrEqualTo(400));
      expect(
        tester.getSize(_library).width,
        anyOf(72, greaterThanOrEqualTo(280)),
      );
    }
  });

  testWidgets('mock shell library views stay stable', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(1280, 800));
    // Library search field.
    await tester.tap(find.byTooltip('搜索音乐库'));
    await tester.pumpAndSettle();
    final librarySearch = find.descendant(
      of: _library,
      matching: find.byType(TextField),
    );
    expect(librarySearch, findsOneWidget);
    await tester.enterText(librarySearch, 'Nova');
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'library filter');
    await tester.enterText(librarySearch, '');
    await tester.pumpAndSettle();

    // Grid view.
    await tester.tap(find.byTooltip('排序和视图'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('网格').last);
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'library grid');
    await _dragPanel(tester, _library, -300);
    _expectNoErrors(tester, 'library grid scroll');

    // Compact list view.
    await tester.tap(find.byTooltip('排序和视图'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('紧凑').last);
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'library compact');
    await _dragPanel(tester, _library, -300);
    _expectNoErrors(tester, 'library compact scroll');

    // Create menu.
    await tester.tap(find.byTooltip('创建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('创建播放列表').last);
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'library create menu');

    // Collapsed rail list.
    await tester.tap(find.text('你的音乐库'));
    await tester.pumpAndSettle();
    expect(tester.getSize(_library).width, closeTo(72, .1));
    await _dragPanel(tester, _library, -300);
    _expectNoErrors(tester, 'collapsed library scroll');
  });

  testWidgets('mock shell pages stay stable at 400px main width', (
    WidgetTester tester,
  ) async {
    // 72 (collapsed rail) is expanded to 280, right panel 280, gaps 32:
    // 992 - 32 - 280 - 280 = 400 main width.
    await _pumpShell(tester, const Size(992, 700));
    await tester.tap(find.byTooltip('展开音乐库'));
    await tester.pumpAndSettle();
    expect(tester.getSize(_main).width, closeTo(400, .1));
    expect(_right, findsOneWidget);
    _expectNoErrors(tester, '400px home');

    await _searchFor(tester, 'artist');
    _expectNoErrors(tester, '400px search');
    for (final chip in <String>['单曲', '歌单', '艺术家', '全部']) {
      await tester.tap(find.text(chip).first);
      await tester.pumpAndSettle();
      _expectNoErrors(tester, '400px search filter $chip');
    }
    await tester.tap(
      find.descendant(of: _main, matching: find.byType(MockArtwork)).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('热门歌曲'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await _dragPanel(tester, _main, -400);
      _expectNoErrors(tester, '400px artist scroll $i');
    }
    await _back(tester);

    await _searchFor(tester, 'album');
    await tester.tap(
      find.descendant(of: _main, matching: find.byType(MockArtwork)).first,
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await _dragPanel(tester, _main, -400);
      _expectNoErrors(tester, '400px album scroll $i');
    }
    await _back(tester);

    await tester.tap(find.byTooltip('浏览'));
    await tester.pumpAndSettle();
    _expectNoErrors(tester, '400px browse');
    await tester.tap(
      find.descendant(of: _main, matching: find.text('流行')).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _main, matching: find.text('流行 热门')),
      findsOneWidget,
    );
    _expectNoErrors(tester, '400px mood');
    for (var i = 0; i < 3; i++) {
      await _dragPanel(tester, _main, -400);
      _expectNoErrors(tester, '400px mood scroll $i');
    }
    await _back(tester);

    await tester.tap(find.byTooltip('账号'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置').last);
    await tester.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      await _dragPanel(tester, _main, -500);
      _expectNoErrors(tester, '400px settings scroll $i');
    }
    await _back(tester);

    for (var i = 0; i < 3; i++) {
      await _dragPanel(tester, _right, -400);
      _expectNoErrors(tester, '400px now playing scroll $i');
    }
    await tester.tap(find.byIcon(Icons.queue_music));
    await tester.pumpAndSettle();
    _expectNoErrors(tester, '400px queue');
  });

  testWidgets('mock shell phase 3 search, lyrics and keyboard flows', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(1280, 800));

    await _searchFor(tester, 'artist');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'search submitted');

    await tester.tap(find.byTooltip('清除搜索'));
    await tester.pumpAndSettle();
    expect(find.text('最近搜索'), findsOneWidget);
    await tester.tap(find.text('artist').first);
    await tester.pumpAndSettle();
    expect(find.text('最佳结果'), findsOneWidget);
    _expectNoErrors(tester, 'recent search reopen');

    await _searchFor(tester, 'zzzzzz');
    expect(find.text('未找到“zzzzzz”'), findsOneWidget);
    await tester.tap(find.text('单曲').first);
    await tester.pumpAndSettle();
    expect(find.text('未找到单曲“zzzzzz”'), findsOneWidget);
    _expectNoErrors(tester, 'empty search filter');

    await tester.tap(find.byTooltip('歌词'));
    await tester.pumpAndSettle();
    expect(find.text('第一行歌词'), findsOneWidget);
    _expectNoErrors(tester, 'standalone lyrics route');
    // The first Escape leaves the still-focused search box, the second
    // leaves the lyrics route.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('第一行歌词'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pumpAndSettle();
    expect(find.byTooltip('退出全屏'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byTooltip('退出全屏'), findsNothing);
    _expectNoErrors(tester, 'fullscreen shortcuts');
  });

  testWidgets('mock shell import transfer flow stays stable', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(992, 700));
    await tester.tap(find.byTooltip('创建'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('从 Spotify 导入').last);
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'transfer start');
    expect(find.text('连接 Spotify'), findsOneWidget);

    await tester.tap(find.text('连接 Spotify'));
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'transfer choose');
    expect(find.text('喜欢的歌曲'), findsOneWidget);
    expect(find.text('Mock User'), findsOneWidget);

    for (var i = 0; i < 6 && find.text('开始导入').evaluate().isEmpty; i++) {
      await _dragPanel(tester, _main, -400);
      _expectNoErrors(tester, 'transfer choose scroll $i');
    }
    expect(find.text('开始导入'), findsOneWidget);
    await tester.ensureVisible(find.text('开始导入'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'transfer results');
    expect(find.text('导入完成（模拟）'), findsWidgets);
  });

  testWidgets('mock shell resizes cleanly on settings page', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(1600, 900));
    await tester.tap(find.byTooltip('账号'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置').last);
    await tester.pumpAndSettle();

    for (final size in <Size>[
      const Size(1280, 800),
      const Size(1100, 700),
      const Size(980, 700),
      const Size(860, 700),
      const Size(1600, 900),
    ]) {
      await _resize(tester, size);
      _expectNoErrors(
        tester,
        'settings ${size.width.toInt()}x${size.height.toInt()}',
      );
      expect(tester.getSize(_main).width, greaterThanOrEqualTo(400));
    }
  });
}
