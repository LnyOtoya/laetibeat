import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../core/services/window_service.dart';

/// 桌面端页面内顶部栏。
///
/// GTK 原生装饰由 runner 关闭，这里负责拖拽和窗口控制按钮。
class DesktopTitleBar extends ConsumerWidget {
  const DesktopTitleBar({
    super.key,
    required this.sidebarVisible,
    required this.playbackDockVisible,
    required this.onToggleSidebar,
    required this.onTogglePlaybackDock,
    required this.onOpenSettings,
  });

  final bool sidebarVisible;
  final bool playbackDockVisible;
  final VoidCallback onToggleSidebar;
  final VoidCallback onTogglePlaybackDock;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final window = ref.read(windowServiceProvider);

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: EdgeInsets.symmetric(horizontal: theme.spacing.xs),
      child: Row(
        children: <Widget>[
          M3EIconButton(
            size: M3EIconButtonSize.xs,
            icon: const Icon(M3EIcons.view_list),
            tooltip: sidebarVisible ? '隐藏侧栏' : '显示侧栏',
            onPressed: onToggleSidebar,
          ),
          const SizedBox(width: 2),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => window.startDragging(),
              onDoubleTap: window.toggleMaximize,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: theme.spacing.sm),
                  child: Text(
                    'Laetibeat',
                    style: theme.typeScale.labelMedium.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          M3EIconButton(
            size: M3EIconButtonSize.xs,
            icon: const Icon(M3EIcons.settings),
            tooltip: '设置',
            onPressed: onOpenSettings,
          ),
          M3EIconButton(
            size: M3EIconButtonSize.xs,
            icon: Icon(
              playbackDockVisible
                  ? M3EIcons.play_circle_outline
                  : M3EIcons.queue_music,
            ),
            tooltip: playbackDockVisible ? '隐藏播放器' : '显示播放器',
            onPressed: onTogglePlaybackDock,
          ),
          const SizedBox(width: 4),
          M3EIconButton(
            size: M3EIconButtonSize.xs,
            icon: const Icon(M3EIcons.minimize),
            tooltip: '最小化',
            onPressed: window.minimize,
          ),
          M3EIconButton(
            size: M3EIconButtonSize.xs,
            icon: const Icon(M3EIcons.crop_square),
            tooltip: '最大化',
            onPressed: window.toggleMaximize,
          ),
          M3EIconButton(
            size: M3EIconButtonSize.xs,
            icon: const Icon(M3EIcons.close),
            tooltip: '关闭',
            onPressed: window.close,
          ),
        ],
      ),
    );
  }
}
