import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/pages/expressive/desktop/shell/desktop_shell_layout.dart';

void main() {
  DesktopShellLayout resolve(
    double width, {
    bool sidebar = true,
    bool dock = true,
    double sidebarWidth = kDesktopSidebarDefaultWidth,
    double dockWidth = kDesktopDockDefaultWidth,
  }) {
    return DesktopShellLayout.resolve(
      availableWidth: width,
      sidebarVisible: sidebar,
      sidebarWidth: sidebarWidth,
      playbackDockVisible: dock,
      playbackDockWidth: dockWidth,
    );
  }

  test('wide windows keep both side panes at their preferred widths', () {
    final layout = resolve(1200);

    expect(layout.showSidebar, isTrue);
    expect(layout.showPlaybackDock, isTrue);
    expect(layout.sidebarWidth, kDesktopSidebarDefaultWidth);
    expect(layout.playbackDockWidth, kDesktopDockDefaultWidth);
    expect(layout.contentWidth, greaterThanOrEqualTo(kDesktopContentMinWidth));
  });

  test('narrow windows keep the playback dock and collapse the sidebar', () {
    final layout = resolve(900);

    expect(layout.showSidebar, isFalse);
    expect(layout.showPlaybackDock, isTrue);
    expect(layout.sidebarWidth, 0);
    expect(layout.contentWidth, greaterThanOrEqualTo(kDesktopContentMinWidth));
  });

  test('dock yields to the sidebar when the dock cannot fit alone', () {
    final layout = resolve(800);

    expect(layout.showSidebar, isTrue);
    expect(layout.showPlaybackDock, isFalse);
    expect(layout.playbackDockWidth, 0);
    expect(layout.contentWidth, greaterThanOrEqualTo(kDesktopContentMinWidth));
  });

  test('very narrow windows collapse both side panes', () {
    final layout = resolve(500);

    expect(layout.showSidebar, isFalse);
    expect(layout.showPlaybackDock, isFalse);
    expect(layout.sidebarWidth, 0);
    expect(layout.playbackDockWidth, 0);
    expect(layout.contentWidth, 500);
  });

  test('both panes fit at minimum widths on the boundary', () {
    final layout = resolve(
      kDesktopSidebarMinWidth +
          kDesktopDockMinWidth +
          kDesktopContentMinWidth +
          kDesktopResizeHandleWidth * 2,
    );

    expect(layout.showSidebar, isTrue);
    expect(layout.showPlaybackDock, isTrue);
    expect(layout.sidebarWidth, kDesktopSidebarMinWidth);
    expect(layout.playbackDockWidth, kDesktopDockMinWidth);
    expect(layout.contentWidth, kDesktopContentMinWidth);
  });

  test('single pane width is clamped to keep content readable', () {
    final layout = resolve(700, dock: false);

    expect(layout.showSidebar, isTrue);
    expect(layout.showPlaybackDock, isFalse);
    expect(layout.sidebarWidth, lessThan(kDesktopSidebarDefaultWidth));
    expect(layout.contentWidth, kDesktopContentMinWidth);
  });

  test('a pane that cannot fit alone stays hidden', () {
    final layout = resolve(700, sidebar: false);

    expect(layout.showSidebar, isFalse);
    expect(layout.showPlaybackDock, isFalse);
    expect(layout.contentWidth, 700);
  });

  test('drag limits account for the other visible pane', () {
    final layout = resolve(1100);

    expect(layout.showSidebar, isTrue);
    expect(layout.showPlaybackDock, isTrue);
    expect(
      layout.sidebarWidth + layout.playbackDockWidth,
      lessThanOrEqualTo(
        1100 - kDesktopContentMinWidth - kDesktopResizeHandleWidth * 2,
      ),
    );
    expect(layout.maxSidebarWidth, lessThanOrEqualTo(kDesktopSidebarMaxWidth));
    expect(
      layout.maxPlaybackDockWidth,
      lessThanOrEqualTo(kDesktopDockMaxWidth),
    );
  });
}
