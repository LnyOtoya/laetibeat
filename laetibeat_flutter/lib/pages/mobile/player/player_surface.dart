import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/design.dart';
import '../../../widgets/player/cover_provider.dart';
import '../../../widgets/player/playback_panel.dart';
import '../mobile_navigation.dart';
import 'mini_player_content.dart';
import 'mobile_playback_page.dart';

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
  bool get isVisible => progress > 0.001;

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

  @override
  Widget build(BuildContext context) {
    final PlaybackCover? coverInfo = ref.watch(playbackCoverProvider).value;

    return PlaybackCoverScope(
      child: AnimatedBuilder(
        animation: controller,
        builder: (BuildContext context, Widget? child) {
          final M3EThemeData theme = M3ETheme.of(context);
          final Color surfaceColor = playbackPanelBackground(theme, coverInfo);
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
              const double pageHalf = 0.50;
              const double pageHalfOpacity = 0.30;
              const double pageFull = 1.0;
              final double miniOpacity = (1 - progress / miniFadeEnd).clamp(
                0.0,
                1.0,
              );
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

              return Stack(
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
                              child: ColoredBox(color: surfaceColor),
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
                                    child: const MobilePlaybackPage(),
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
                ],
              );
            },
          );
        },
      ),
    );
  }
}
