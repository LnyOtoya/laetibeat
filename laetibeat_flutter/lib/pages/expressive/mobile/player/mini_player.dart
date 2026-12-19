import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/player/player_provider.dart';
import '../mobile_navigation.dart';
import '../../../../widgets/player/mini_player_shelf.dart';
import 'player_surface.dart';

/// 移动端全局迷你播放器。
///
/// 点击或上拉时通过 [PlayerSurfaceController] 连续展开全屏播放页；具体
/// shelf 视觉由 [MiniPlayerShelf] 提供，展开态会在播放器表面顶部复用同一
/// 份内容。
class MiniPlayer extends ConsumerStatefulWidget {
  const MiniPlayer({
    super.key,
    required this.controller,
    this.standalone = false,
  });

  final PlayerSurfaceController controller;

  /// True when the shelf is shown without the bottom navigation bar beneath it.
  final bool standalone;

  /// shelf 高度，含文本放大时的余量。
  static double resolvedHeight(BuildContext context) {
    return MiniPlayerShelf.resolvedHeight(context);
  }

  @override
  ConsumerState<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends ConsumerState<MiniPlayer> {
  bool _surfaceOpen = false;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  }

  void _ensureSurface() {
    if (_surfaceOpen || !mounted) return;
    _surfaceOpen = true;
    final RenderObject? renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      widget.controller.setSourceRect(
        renderObject.localToGlobal(Offset.zero) & renderObject.size,
      );
    }
    unawaited(
      openPlayerSurface(widget.controller).whenComplete(() {
        _surfaceOpen = false;
        widget.controller.reset();
      }),
    );
  }

  void _openPlayer() {
    M3EHaptics.trigger(M3EHapticFeedback.light);
    _ensureSurface();
    unawaited(widget.controller.expand(reduceMotion: _reduceMotion));
  }

  Future<void> _closeSurface() async {
    final bool reduceMotion = _reduceMotion;
    await widget.controller.collapse(reduceMotion: reduceMotion);
    if (!_surfaceOpen) return;
    _surfaceOpen = false;
    final navigator = mobileRootNavigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  double _dragStartY = 0;
  Duration _lastEventTimestamp = Duration.zero;
  double _verticalVelocity = 0;
  bool _dragging = false;

  void _onPointerDown(PointerDownEvent event) {
    _dragStartY = event.position.dy;
    _lastEventTimestamp = event.timeStamp;
    _verticalVelocity = 0;
    _dragging = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final int elapsedMicros =
        (event.timeStamp - _lastEventTimestamp).inMicroseconds;
    if (elapsedMicros > 0) {
      _verticalVelocity = event.delta.dy / elapsedMicros * 1000000;
    }
    _lastEventTimestamp = event.timeStamp;

    if (!_dragging) {
      if (_dragStartY - event.position.dy <= 8) return;
      _dragging = true;
      _ensureSurface();
    }
    widget.controller.dragUpdate(
      deltaDy: event.delta.dy,
      availableHeight: widget.controller.sourceTop,
    );
  }

  void _onPointerUp(PointerUpEvent event) {
    if (!_dragging) return;
    _dragging = false;
    final bool shouldExpand =
        widget.controller.progress > 0.3 || _verticalVelocity < -500;
    if (shouldExpand) {
      unawaited(widget.controller.expand(reduceMotion: _reduceMotion));
    } else {
      unawaited(_closeSurface());
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (!_dragging) return;
    _dragging = false;
    if (_surfaceOpen) unawaited(_closeSurface());
  }

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(playerProvider.select((state) => state.current));
    if (track == null) return const SizedBox.shrink();

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openPlayer,
        child: MiniPlayerShelf(
          onTap: _openPlayer,
          standalone: widget.standalone,
        ),
      ),
    );
  }
}
