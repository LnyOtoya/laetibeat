import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../skins/expressive/design/design.dart';
import '../../../../features/player/cover_provider.dart';
import '../../../../widgets/player/playback_panel.dart';
import '../../../../widgets/player/queue_panel.dart';
import '../mobile_navigation.dart';
import '../../../../widgets/player/mini_player_shelf.dart';
import 'mobile_playback_page.dart';
import '../routes.dart';

/// 控制 MiniPlayer 与全屏播放页之间的连续展开进度。
///
/// 0 = 仅 MiniPlayer；1 = 全屏播放页。全屏播放页是一张 top-anchored 的
/// 整页，随进度从 MiniPlayer 的位置向上滑到屏幕顶部。
class PlayerSurfaceController extends ChangeNotifier {
  PlayerSurfaceController({required TickerProvider vsync})
    : _animation = AnimationController.unbounded(vsync: vsync, value: 0) {
    _animation.addListener(notifyListeners);
  }

  final AnimationController _animation;

  double _sourceTop = 0;
  double _sourceHeight = MiniPlayerShelf.height;

  /// MiniPlayer 在屏幕坐标中的顶部位置，打开播放器表面时记录。
  double get sourceTop => _sourceTop;

  /// MiniPlayer 的 shelf 高度。
  double get sourceHeight => _sourceHeight;

  /// MiniPlayer 底部位置。
  double get sourceBottom => _sourceTop + _sourceHeight;

  double get progress => _animation.value.clamp(0.0, 1.0);

  /// 队列 detent 进度：0 = 全屏播放页，1 = 队列展开。
  double get queueProgress => (_animation.value - 1).clamp(0.0, 1.0);
  bool get isVisible => _animation.value > 0.001;
  bool get isQueueOpen => _animation.value > 1.001;

  /// 底边覆盖导航栏的进度，前 30% 拖动内完成。
  double get bottomProgress =>
      Curves.easeOutCubic.transform((progress / 0.30).clamp(0.0, 1.0));

  void setSourceRect(Rect rect) {
    _sourceTop = rect.top;
    _sourceHeight = rect.height;
  }

  Future<void> expand({bool reduceMotion = false}) {
    return _animateTo(
      1,
      M3EMotion.expressiveSpatialDefault,
      reduceMotion: reduceMotion,
    );
  }

  Future<void> collapse({bool reduceMotion = false}) {
    return _animateTo(
      0,
      M3EMotion.expressiveSpatialFast,
      reduceMotion: reduceMotion,
    );
  }

  Future<void> openQueue({bool reduceMotion = false}) {
    return _animateTo(
      2,
      M3EMotion.expressiveSpatialDefault,
      reduceMotion: reduceMotion,
    );
  }

  Future<void> closeQueue({bool reduceMotion = false}) {
    // 关闭队列时不能过冲到 1 以下，否则 progress 会把播放页短暂带下去，
    // 形成一次向下抖动。这里使用无 overshoot 的 spatial spring。
    return _animateTo(1, M3EMotion.aospSpatial, reduceMotion: reduceMotion);
  }

  Future<void> _animateTo(
    double target,
    M3ESpring spring, {
    required bool reduceMotion,
  }) async {
    if (reduceMotion) {
      _animation.value = target;
      return;
    }

    final double current = _animation.value;
    final double velocity = _animation.velocity;
    if ((current - target).abs() < 0.001 && velocity.abs() < 0.001) {
      _animation.value = target;
      return;
    }

    try {
      await _animation
          .animateWith(
            SpringSimulation(
              spring.toDescription(),
              current,
              target,
              velocity,
              tolerance: const Tolerance(velocity: 0.01, distance: 0.01),
              snapToEnd: true,
            ),
          )
          .orCancel;
    } on TickerCanceled {
      // 用户重新拖动时由新的手势接管，不把动画中断视为错误。
    }
  }

  /// 手指向上拖动时 [deltaDy] 为负，展开进度增加。
  void dragUpdate({required double deltaDy, required double availableHeight}) {
    if (availableHeight <= 0) return;
    _animation.stop();
    _animation.value = (_animation.value - deltaDy / availableHeight).clamp(
      0.0,
      1.0,
    );
  }

  /// 队列 detent 下拉/上拉，只在 1..2 区间移动。
  void dragQueueUpdate({
    required double deltaDy,
    required double availableHeight,
  }) {
    if (availableHeight <= 0) return;
    _animation.stop();
    _animation.value = (_animation.value - deltaDy / availableHeight).clamp(
      1.0,
      2.0,
    );
  }

  void stop() => _animation.stop();

  void reset() {
    _animation.stop();
    _animation.value = 0;
  }

  @override
  void dispose() {
    _animation.removeListener(notifyListeners);
    _animation.dispose();
    super.dispose();
  }
}

/// 打开播放器表面 route。
///
/// route 使用透明背景和零时长转场；实际位置由 [PlayerSurfaceController]
/// 驱动，因此 MiniPlayer 拖动时整页播放器会跟手向上移动。
Future<void> openPlayerSurface(PlayerSurfaceController controller) {
  final navigator = mobileRootNavigatorKey.currentState;
  if (navigator == null) return Future<void>.value();
  return navigator.push<void>(
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: MobileRoutes.playback),
      opaque: false,
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) => PlayerSurfacePage(controller: controller),
    ),
  );
}

class PlayerSurfacePage extends ConsumerStatefulWidget {
  const PlayerSurfacePage({super.key, required this.controller});

  final PlayerSurfaceController controller;

  @override
  ConsumerState<PlayerSurfacePage> createState() => _PlayerSurfacePageState();
}

class _PlayerSurfacePageState extends ConsumerState<PlayerSurfacePage> {
  bool _activeDrag = false;

  PlayerSurfaceController get controller => widget.controller;

  Future<void> _finishDrag(BuildContext context, double velocity) async {
    final bool shouldCollapse = controller.progress < 0.7 || velocity > 500;
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (shouldCollapse) {
      await controller.collapse(reduceMotion: reduceMotion);
      if (context.mounted) {
        Navigator.of(context).maybePop();
      }
    } else {
      await controller.expand(reduceMotion: reduceMotion);
    }
  }

  Future<void> _finishQueueDrag(double velocity) async {
    final bool shouldClose = controller.queueProgress < 0.5 || velocity > 500;
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (shouldClose) {
      await controller.closeQueue(reduceMotion: reduceMotion);
    } else {
      await controller.openQueue(reduceMotion: reduceMotion);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlaybackCover? coverInfo = ref.watch(playbackCoverProvider).value;

    return PlaybackCoverScope(
      accentCanvas: true,
      child: AnimatedBuilder(
        animation: controller,
        builder: (BuildContext context, Widget? child) {
          final M3EThemeData theme = M3ETheme.of(context);
          final Color surfaceColor = playbackPanelBackground(
            context,
            theme,
            coverInfo,
          );
          final double progress = controller.progress;
          return LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double height = constraints.maxHeight;
              final double sourceTop = controller.sourceTop.clamp(0.0, height);
              final double sourceHeight = controller.sourceHeight.clamp(
                0.0,
                height,
              );
              final double sourceBottom = (sourceTop + sourceHeight).clamp(
                0.0,
                height,
              );
              final double pageTop = sourceTop * (1 - progress);
              final double pageBottom =
                  sourceBottom +
                  (height - sourceBottom) * controller.bottomProgress;
              final double pageHeight = (pageBottom - pageTop).clamp(
                0.0,
                height,
              );
              final double dragRange = sourceTop > 1 ? sourceTop : height;
              final double topRadius = AppRadii.xl * (1 - progress);
              final double bottomRadius = AppRadii.xs * (1 - progress);
              const double miniFadeEnd = 0.88;
              const double pageFadeStart = 0.30;
              const double sheetFadeEnd = 0.70;
              const double pageHalf = 0.50;
              const double pageHalfOpacity = 0.30;
              const double pageFull = 1.0;
              final bool reduceMotion =
                  MediaQuery.maybeOf(context)?.disableAnimations ?? false;
              final double miniOpacity = (1 - progress / miniFadeEnd).clamp(
                0.0,
                1.0,
              );
              final double sheetSurfaceOpacity = Curves.easeInOutCubic
                  .transform((progress / sheetFadeEnd).clamp(0.0, 1.0));
              final double queueProgress = controller.queueProgress;
              final double queuePanelHeight = height * 0.62;
              final double queueOffset = (1 - queueProgress) * queuePanelHeight;
              final double fullOpacity;
              if (progress <= pageFadeStart) {
                fullOpacity = 0;
              } else if (progress <= pageHalf) {
                fullOpacity =
                    pageHalfOpacity *
                    ((progress - pageFadeStart) / (pageHalf - pageFadeStart));
              } else if (progress <= pageFull) {
                fullOpacity =
                    pageHalfOpacity +
                    (1 - pageHalfOpacity) *
                        ((progress - pageHalf) / (pageFull - pageHalf));
              } else {
                fullOpacity = 1;
              }

              final accent = PlaybackAccentColors.maybeOf(context);
              final overlayStyle = _playerSystemUiStyle(
                background: accent?.background ?? theme.colorScheme.surface,
                foreground: accent?.foreground ?? theme.colorScheme.onSurface,
              );
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: overlayStyle,
                child: PopScope(
                  canPop: !controller.isQueueOpen,
                  onPopInvokedWithResult: (bool didPop, Object? result) {
                    debugPrint(
                      '[PlayerSurface] didPop=$didPop, '
                      'progress=${controller.progress}',
                    );
                    if (didPop) {
                      controller.reset();
                      debugPrint(
                        '[PlayerSurface] after reset: ${controller.progress}',
                      );
                      return;
                    }

                    if (!didPop && controller.isQueueOpen) {
                      controller.closeQueue(reduceMotion: reduceMotion);
                    }
                  },
                  child: Stack(
                    children: <Widget>[
                      const Positioned.fill(
                        child: ModalBarrier(
                          dismissible: false,
                          color: Colors.transparent,
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: pageTop,
                        height: pageHeight,
                        child: ClipRRect(
                          key: const ValueKey<String>('player_surface_sheet'),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(topRadius),
                            bottom: Radius.circular(bottomRadius),
                          ),
                          child: ClipRect(
                            child: Stack(
                              children: <Widget>[
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: surfaceColor.withValues(
                                      alpha: sheetSurfaceOpacity,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  height: height,
                                  child: IgnorePointer(
                                    ignoring: progress < 0.55,
                                    child: Opacity(
                                      key: const ValueKey<String>(
                                        'player_surface_full_opacity',
                                      ),
                                      opacity: fullOpacity,
                                      child: GestureDetector(
                                        key: const ValueKey<String>(
                                          'player_surface_collapse_drag',
                                        ),
                                        behavior: HitTestBehavior.translucent,
                                        onVerticalDragStart:
                                            (DragStartDetails details) {
                                              // 底部控制区保留原有手势。
                                              if (details.localPosition.dy >
                                                  height * 0.72) {
                                                _activeDrag = false;
                                                return;
                                              }
                                              _activeDrag = true;
                                              controller.stop();
                                            },
                                        onVerticalDragUpdate:
                                            (DragUpdateDetails details) {
                                              if (!_activeDrag) return;
                                              controller.dragUpdate(
                                                deltaDy: details.delta.dy,
                                                availableHeight: dragRange,
                                              );
                                            },
                                        onVerticalDragEnd:
                                            (DragEndDetails details) {
                                              if (!_activeDrag) return;
                                              _activeDrag = false;
                                              _finishDrag(
                                                context,
                                                details.primaryVelocity ?? 0,
                                              );
                                            },
                                        onVerticalDragCancel: () =>
                                            _activeDrag = false,
                                        child: MobilePlaybackPage(
                                          onOpenQueue: () =>
                                              controller.openQueue(
                                                reduceMotion: reduceMotion,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  key: const ValueKey<String>(
                                    'player_surface_mini_header',
                                  ),
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  height: sourceHeight,
                                  child: IgnorePointer(
                                    child: Opacity(
                                      key: const ValueKey<String>(
                                        'player_surface_mini_opacity',
                                      ),
                                      opacity: miniOpacity,
                                      child: const MiniPlayerShelf(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (queueProgress > 0.001) ...[
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => controller.closeQueue(
                              reduceMotion: reduceMotion,
                            ),
                            child: ColoredBox(
                              color: theme.colorScheme.scrim.withValues(
                                alpha: 0.18 * queueProgress,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: queuePanelHeight,
                          child: Transform.translate(
                            offset: Offset(0, queueOffset),
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppRadii.xxl),
                              ),
                              child: QueuePanel(
                                showGrabber: true,
                                onClose: () => controller.closeQueue(
                                  reduceMotion: reduceMotion,
                                ),
                                onVerticalDragStart: (_) => controller.stop(),
                                onVerticalDragUpdate:
                                    (DragUpdateDetails details) {
                                      controller.dragQueueUpdate(
                                        deltaDy: details.delta.dy,
                                        availableHeight: queuePanelHeight,
                                      );
                                    },
                                onVerticalDragEnd: (DragEndDetails details) {
                                  _finishQueueDrag(
                                    details.primaryVelocity ?? 0,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

SystemUiOverlayStyle _playerSystemUiStyle({
  required Color background,
  required Color foreground,
}) {
  final Brightness iconBrightness = foreground.computeLuminance() > 0.5
      ? Brightness.dark
      : Brightness.light;
  final Brightness statusBarBrightness = background.computeLuminance() > 0.5
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: iconBrightness,
    systemNavigationBarIconBrightness: iconBrightness,
    statusBarBrightness: statusBarBrightness,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  );
}
