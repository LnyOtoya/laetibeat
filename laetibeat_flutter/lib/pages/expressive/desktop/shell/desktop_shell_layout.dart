import 'dart:math' as math;

/// 桌面三栏的宽度常量。
///
/// 这些值只描述桌面 Shell 的排版约束，不参与业务状态。
const double kDesktopSidebarDefaultWidth = 260;
const double kDesktopSidebarMinWidth = 200;
const double kDesktopSidebarMaxWidth = 360;
const double kDesktopDockDefaultWidth = 380;
const double kDesktopDockMinWidth = 320;
const double kDesktopDockMaxWidth = 560;
const double kDesktopContentMinWidth = 480;
const double kDesktopResizeHandleWidth = 8;

/// 一次布局计算的结果。
///
/// 侧栏与播放器 Dock 的“偏好显隐”来自 DesktopShellState，但窗口变窄后
/// 它们未必放得下。这里把偏好转换为实际可渲染的宽度，保证三栏永不溢出：
/// 1. 两者都能放下时，先压缩播放器 Dock，再压缩侧栏；
/// 2. 放不下两者时，播放器 Dock 优先；
/// 3. 单独一个也放不下时，收起该区域，把宽度留给内容区。
class DesktopShellLayout {
  const DesktopShellLayout({
    required this.showSidebar,
    required this.sidebarWidth,
    required this.showPlaybackDock,
    required this.playbackDockWidth,
    required this.contentWidth,
    required this.maxSidebarWidth,
    required this.maxPlaybackDockWidth,
  });

  /// 实际显示的侧栏状态。
  final bool showSidebar;

  /// 实际渲染的侧栏宽度；隐藏时为 0。
  final double sidebarWidth;

  /// 实际显示的播放器 Dock 状态。
  final bool showPlaybackDock;

  /// 实际渲染的播放器 Dock 宽度；隐藏时为 0。
  final double playbackDockWidth;

  /// 中间内容区可用的宽度。
  final double contentWidth;

  /// 拖拽侧栏时允许的最大宽度。
  final double maxSidebarWidth;

  /// 拖拽播放器 Dock 时允许的最大宽度。
  final double maxPlaybackDockWidth;

  factory DesktopShellLayout.resolve({
    required double availableWidth,
    required bool sidebarVisible,
    required double sidebarWidth,
    required bool playbackDockVisible,
    required double playbackDockWidth,
  }) {
    final width = math.max(0.0, availableWidth);

    var showSidebar = sidebarVisible;
    var showDock = playbackDockVisible;
    var sidebar = showSidebar
        ? _clamp(sidebarWidth, kDesktopSidebarMinWidth, kDesktopSidebarMaxWidth)
        : 0.0;
    var dock = showDock
        ? _clamp(playbackDockWidth, kDesktopDockMinWidth, kDesktopDockMaxWidth)
        : 0.0;

    final sidebarAloneFits = _fitsAlone(width, kDesktopSidebarMinWidth);
    final dockAloneFits = _fitsAlone(width, kDesktopDockMinWidth);
    final bothFit =
        width >=
        kDesktopSidebarMinWidth +
            kDesktopDockMinWidth +
            kDesktopContentMinWidth +
            kDesktopResizeHandleWidth * 2;

    // 两者无法同时容纳时，播放器 Dock 优先；它自己也放不下时退回侧栏。
    if (showSidebar && showDock && !bothFit) {
      if (dockAloneFits) {
        showSidebar = false;
      } else if (sidebarAloneFits) {
        showDock = false;
      } else {
        showSidebar = false;
        showDock = false;
      }
    }

    if (showSidebar && !sidebarAloneFits) showSidebar = false;
    if (showDock && !dockAloneFits) showDock = false;

    if (showSidebar && showDock) {
      final budget =
          width - kDesktopContentMinWidth - kDesktopResizeHandleWidth * 2;
      // 先压缩 Dock，尽量保留用户偏好的侧栏宽度。
      dock = math.min(dock, math.max(kDesktopDockMinWidth, budget - sidebar));
      sidebar = math.min(
        sidebar,
        math.max(kDesktopSidebarMinWidth, budget - dock),
      );
    } else if (showSidebar) {
      final budget =
          width - kDesktopContentMinWidth - kDesktopResizeHandleWidth;
      sidebar = math.min(sidebar, math.max(kDesktopSidebarMinWidth, budget));
    } else if (showDock) {
      final budget =
          width - kDesktopContentMinWidth - kDesktopResizeHandleWidth;
      dock = math.min(dock, math.max(kDesktopDockMinWidth, budget));
    }

    if (!showSidebar) sidebar = 0;
    if (!showDock) dock = 0;

    final handleCount = (showSidebar ? 1 : 0) + (showDock ? 1 : 0);
    final content = math.max(
      0.0,
      width - sidebar - dock - kDesktopResizeHandleWidth * handleCount,
    );
    final (maxSidebar, maxDock) = _maxDragWidths(
      width: width,
      showSidebar: showSidebar,
      sidebar: sidebar,
      showDock: showDock,
      dock: dock,
    );

    return DesktopShellLayout(
      showSidebar: showSidebar,
      sidebarWidth: sidebar,
      showPlaybackDock: showDock,
      playbackDockWidth: dock,
      contentWidth: content,
      maxSidebarWidth: maxSidebar,
      maxPlaybackDockWidth: maxDock,
    );
  }
}

bool _fitsAlone(double width, double paneMinWidth) {
  return width >=
      paneMinWidth + kDesktopContentMinWidth + kDesktopResizeHandleWidth;
}

(double, double) _maxDragWidths({
  required double width,
  required bool showSidebar,
  required double sidebar,
  required bool showDock,
  required double dock,
}) {
  if (showSidebar && showDock) {
    final budget =
        width - kDesktopContentMinWidth - kDesktopResizeHandleWidth * 2;
    final maxSidebar = math.max(
      kDesktopSidebarMinWidth,
      math.min(kDesktopSidebarMaxWidth, budget - dock),
    );
    final maxDock = math.max(
      kDesktopDockMinWidth,
      math.min(kDesktopDockMaxWidth, budget - sidebar),
    );
    return (maxSidebar, maxDock);
  }
  if (showSidebar) {
    final budget = width - kDesktopContentMinWidth - kDesktopResizeHandleWidth;
    final maxSidebar = math.max(
      kDesktopSidebarMinWidth,
      math.min(kDesktopSidebarMaxWidth, budget),
    );
    return (maxSidebar, kDesktopDockMaxWidth);
  }
  if (showDock) {
    final budget = width - kDesktopContentMinWidth - kDesktopResizeHandleWidth;
    final maxDock = math.max(
      kDesktopDockMinWidth,
      math.min(kDesktopDockMaxWidth, budget),
    );
    return (kDesktopSidebarMaxWidth, maxDock);
  }
  return (kDesktopSidebarMaxWidth, kDesktopDockMaxWidth);
}

double _clamp(double value, double min, double max) =>
    value < min ? min : (value > max ? max : value);
