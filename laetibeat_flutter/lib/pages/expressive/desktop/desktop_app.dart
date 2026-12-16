import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../app/app_mode.dart';
import 'desktop_navigation.dart';
import 'desktop_title_bar.dart';
import 'shell/desktop_content.dart';
import 'shell/desktop_mini_player.dart';
import 'shell/desktop_playback_dock.dart';
import 'shell/desktop_resize_handle.dart';
import 'shell/desktop_sidebar.dart';
import 'shell/desktop_shell_controller.dart';

/// 桌面端唯一入口：顶部栏 + 可折叠侧栏 + 内容区 + 播放器 Dock。
class DesktopApp extends ConsumerWidget {
  const DesktopApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final shell = ref.watch(desktopShellProvider);
    final controller = ref.read(desktopShellProvider.notifier);

    ref.listen<AppMode>(appModeProvider, (previous, next) {
      if (previous == next) return;
      final destination = ref.read(desktopShellProvider).destination;
      if (desktopDestinationAvailable(next, destination)) return;
      controller.selectDestination(desktopInitialDestinationFor(next));
    });

    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Column(
        children: <Widget>[
          DesktopTitleBar(
            sidebarVisible: shell.sidebarVisible,
            playbackDockVisible: shell.playbackDockVisible,
            onToggleSidebar: () => unawaited(controller.toggleSidebar()),
            onTogglePlaybackDock: () =>
                unawaited(controller.togglePlaybackDock()),
            onOpenSettings: () =>
                controller.selectDestination(DesktopDestination.settings),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return _buildThreePane(
                  context: context,
                  ref: ref,
                  mode: mode,
                  shell: shell,
                  constraints: constraints,
                );
              },
            ),
          ),
          if (!shell.playbackDockVisible)
            DesktopMiniPlayer(
              onExpand: () =>
                  unawaited(controller.setPlaybackDockVisible(true)),
            ),
        ],
      ),
    );
  }

  Widget _buildThreePane({
    required BuildContext context,
    required WidgetRef ref,
    required AppMode mode,
    required DesktopShellState shell,
    required BoxConstraints constraints,
  }) {
    final controller = ref.read(desktopShellProvider.notifier);
    final showSidebar = shell.sidebarVisible;
    final showDock = shell.playbackDockVisible;
    final handleWidth = kDesktopResizeHandleWidth;
    final handleCount = (showSidebar ? 1 : 0) + (showDock ? 1 : 0);
    final available = constraints.maxWidth;
    final maxTotalSide = math.max(
      0.0,
      available - handleWidth * handleCount - kDesktopContentMinWidth,
    );

    var sidebarWidth = showSidebar ? shell.sidebarWidth : 0.0;
    var dockWidth = showDock ? shell.playbackDockWidth : 0.0;

    if (sidebarWidth + dockWidth > maxTotalSide) {
      final overflow = sidebarWidth + dockWidth - maxTotalSide;
      final dockReduction = math.min(
        overflow,
        math.max(0.0, dockWidth - kDesktopDockMinWidth),
      );
      dockWidth -= dockReduction;
      final remaining = sidebarWidth + dockWidth - maxTotalSide;
      if (remaining > 0) {
        sidebarWidth = math.max(
          kDesktopSidebarMinWidth,
          sidebarWidth - remaining,
        );
      }
    }

    final maxSidebarWidth = math.max(
      kDesktopSidebarMinWidth,
      math.min(kDesktopSidebarMaxWidth, maxTotalSide - dockWidth),
    );
    final maxDockWidth = math.max(
      kDesktopDockMinWidth,
      math.min(kDesktopDockMaxWidth, maxTotalSide - sidebarWidth),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showSidebar) ...<Widget>[
          SizedBox(
            width: sidebarWidth,
            child: DesktopSidebar(
              mode: mode,
              selectedDestination: shell.destination,
              onSelect: controller.selectDestination,
            ),
          ),
          DesktopResizeHandle(
            semanticLabel: '调整侧栏宽度',
            onDrag: (delta) =>
                controller.resizeSidebar(delta, maxWidth: maxSidebarWidth),
            onDragEnd: () => unawaited(controller.commitSidebarWidth()),
            onDoubleTap: controller.resetSidebarWidth,
          ),
        ],
        Expanded(
          child: ColoredBox(
            color: M3ETheme.of(context).colorScheme.surface,
            child: DesktopContent(mode: mode, destination: shell.destination),
          ),
        ),
        if (showDock) ...<Widget>[
          DesktopResizeHandle(
            semanticLabel: '调整播放器宽度',
            onDrag: (delta) =>
                controller.resizePlaybackDock(-delta, maxWidth: maxDockWidth),
            onDragEnd: () => unawaited(controller.commitPlaybackDockWidth()),
            onDoubleTap: controller.resetPlaybackDockWidth,
          ),
          SizedBox(width: dockWidth, child: const DesktopPlaybackDock()),
        ],
      ],
    );
  }
}
