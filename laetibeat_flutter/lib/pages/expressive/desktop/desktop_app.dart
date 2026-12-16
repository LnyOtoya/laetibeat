import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_mode.dart';
import 'desktop_navigation.dart';
import 'desktop_title_bar.dart';
import 'shell/desktop_content.dart';
import 'shell/desktop_mini_player.dart';
import 'shell/desktop_playback_dock.dart';
import 'shell/desktop_resize_handle.dart';
import 'shell/desktop_sidebar.dart';
import 'shell/desktop_shell_controller.dart';
import 'shell/desktop_shell_layout.dart';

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
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final layout = DesktopShellLayout.resolve(
            availableWidth: constraints.maxWidth,
            sidebarVisible: shell.sidebarVisible,
            sidebarWidth: shell.sidebarWidth,
            playbackDockVisible: shell.playbackDockVisible,
            playbackDockWidth: shell.playbackDockWidth,
          );

          return Column(
            children: <Widget>[
              DesktopTitleBar(
                sidebarVisible: layout.showSidebar,
                playbackDockVisible: layout.showPlaybackDock,
                onToggleSidebar: () => unawaited(
                  _toggleSidebar(context, ref, layout, constraints.maxWidth),
                ),
                onTogglePlaybackDock: () => unawaited(
                  _togglePlaybackDock(
                    context,
                    ref,
                    layout,
                    constraints.maxWidth,
                  ),
                ),
                onOpenSettings: () =>
                    controller.selectDestination(DesktopDestination.settings),
              ),
              Expanded(
                child: _buildThreePane(
                  context: context,
                  ref: ref,
                  mode: mode,
                  shell: shell,
                  layout: layout,
                ),
              ),
              if (!layout.showPlaybackDock)
                DesktopMiniPlayer(
                  onExpand: () => unawaited(
                    _showPlaybackDock(context, ref, constraints.maxWidth),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildThreePane({
    required BuildContext context,
    required WidgetRef ref,
    required AppMode mode,
    required DesktopShellState shell,
    required DesktopShellLayout layout,
  }) {
    final controller = ref.read(desktopShellProvider.notifier);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (layout.showSidebar) ...<Widget>[
          SizedBox(
            width: layout.sidebarWidth,
            child: DesktopSidebar(
              mode: mode,
              selectedDestination: shell.destination,
              onSelect: controller.selectDestination,
            ),
          ),
          DesktopResizeHandle(
            semanticLabel: '调整侧栏宽度',
            onDrag: (delta) => controller.resizeSidebar(
              delta,
              maxWidth: layout.maxSidebarWidth,
            ),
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
        if (layout.showPlaybackDock) ...<Widget>[
          DesktopResizeHandle(
            semanticLabel: '调整播放器宽度',
            onDrag: (delta) => controller.resizePlaybackDock(
              -delta,
              maxWidth: layout.maxPlaybackDockWidth,
            ),
            onDragEnd: () => unawaited(controller.commitPlaybackDockWidth()),
            onDoubleTap: controller.resetPlaybackDockWidth,
          ),
          SizedBox(
            width: layout.playbackDockWidth,
            child: const DesktopPlaybackDock(),
          ),
        ],
      ],
    );
  }

  Future<void> _toggleSidebar(
    BuildContext context,
    WidgetRef ref,
    DesktopShellLayout layout,
    double availableWidth,
  ) async {
    if (layout.showSidebar) {
      await ref.read(desktopShellProvider.notifier).setSidebarVisible(false);
      return;
    }
    await _showSidebar(context, ref, layout, availableWidth);
  }

  Future<void> _showSidebar(
    BuildContext context,
    WidgetRef ref,
    DesktopShellLayout layout,
    double availableWidth,
  ) async {
    final shell = ref.read(desktopShellProvider);
    final controller = ref.read(desktopShellProvider.notifier);
    final next = DesktopShellLayout.resolve(
      availableWidth: availableWidth,
      sidebarVisible: true,
      sidebarWidth: shell.sidebarWidth,
      playbackDockVisible: false,
      playbackDockWidth: shell.playbackDockWidth,
    );

    if (!next.showSidebar) {
      _showTooNarrow(context, '侧栏');
      return;
    }

    // 窄窗口下两者不能同时容纳时，让播放器 Dock 为侧栏让位。
    if (layout.showPlaybackDock) {
      await controller.setPlaybackDockVisible(false);
    }
    await controller.setSidebarVisible(true);
  }

  Future<void> _togglePlaybackDock(
    BuildContext context,
    WidgetRef ref,
    DesktopShellLayout layout,
    double availableWidth,
  ) async {
    if (layout.showPlaybackDock) {
      await ref
          .read(desktopShellProvider.notifier)
          .setPlaybackDockVisible(false);
      return;
    }
    await _showPlaybackDock(context, ref, availableWidth);
  }

  Future<void> _showPlaybackDock(
    BuildContext context,
    WidgetRef ref,
    double availableWidth,
  ) async {
    final shell = ref.read(desktopShellProvider);
    final controller = ref.read(desktopShellProvider.notifier);
    final next = DesktopShellLayout.resolve(
      availableWidth: availableWidth,
      sidebarVisible: false,
      sidebarWidth: shell.sidebarWidth,
      playbackDockVisible: true,
      playbackDockWidth: shell.playbackDockWidth,
    );

    if (!next.showPlaybackDock) {
      _showTooNarrow(context, '播放器');
      return;
    }

    // 播放优先：两者无法同时容纳时，布局解析会自动收起侧栏；
    // 这里保留侧栏偏好，隐藏 Dock 后侧栏可自动恢复。
    await controller.setPlaybackDockVisible(true);
  }

  void _showTooNarrow(BuildContext context, String target) {
    M3ESnackbar.show(context, message: '窗口过窄，暂时无法显示$target');
  }
}
