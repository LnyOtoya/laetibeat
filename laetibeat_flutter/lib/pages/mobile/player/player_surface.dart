import 'package:material_ui/material_ui.dart';

import '../../../design/design.dart';
import '../mobile_navigation.dart';
import 'mobile_playback_page.dart';

/// 控制 MiniPlayer 与全屏播放页之间的连续展开进度。
///
/// 0 = 仅 MiniPlayer；1 = 全屏播放页。Phase 2 先用透明 route + 裁剪高度
/// 实现跟手展开，播放页与歌词页 UI 保持原样。
class PlayerSurfaceController extends ChangeNotifier {
  PlayerSurfaceController({required TickerProvider vsync})
    : _animation = AnimationController(
        vsync: vsync,
        duration: AppMotion.standard,
        value: 0,
      ) {
    _animation.addListener(notifyListeners);
  }

  final AnimationController _animation;

  double get progress => _animation.value;
  bool get isVisible => _animation.value > 0.001;

  Future<void> expand() {
    return _animation.animateTo(
      1,
      duration: AppMotion.slow,
      curve: AppMotion.emphasizedCurve,
    );
  }

  Future<void> collapse() {
    return _animation.animateTo(
      0,
      duration: AppMotion.fast,
      curve: AppMotion.standardCurve,
    );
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
/// route 使用透明背景和零时长转场；实际展开高度由 [PlayerSurfaceController]
/// 驱动，因此 MiniPlayer 拖动时全屏播放页会跟手露出。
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

class PlayerSurfacePage extends StatelessWidget {
  const PlayerSurfacePage({super.key, required this.controller});

  final PlayerSurfaceController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final double progress = controller.progress;
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double height = constraints.maxHeight;
            final double visibleHeight = height * progress;
            return Stack(
              children: <Widget>[
                const Positioned.fill(
                  child: ModalBarrier(
                    dismissible: false,
                    color: Colors.transparent,
                  ),
                ),
                if (visibleHeight > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: visibleHeight,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.bottomCenter,
                        minHeight: height,
                        maxHeight: height,
                        child: SizedBox(
                          width: constraints.maxWidth,
                          height: height,
                          child: const MobilePlaybackPage(),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
