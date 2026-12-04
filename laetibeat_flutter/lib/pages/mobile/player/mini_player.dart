import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/player/cover_provider.dart';
import '../../../widgets/player/playback_panel.dart';
import '../../../widgets/player/player_provider.dart';
import '../mobile_navigation.dart';
import 'player_surface.dart';

/// 移动端全局迷你播放器。
///
/// Phase 2 形态：贴在底栏上方的播放器 shelf。点击或上拉时通过
/// [PlayerSurfaceController] 连续展开现有全屏播放页；播放页与歌词页 UI
/// 保持原样。
class MiniPlayer extends ConsumerStatefulWidget {
  const MiniPlayer({super.key, required this.controller});

  final PlayerSurfaceController controller;

  static const double _height = 80;
  static const double _expandedHeight = 96;
  static const double _horizontalMargin = AppSpacing.sm;

  /// shelf 高度，含文本放大时的余量。
  static double resolvedHeight(BuildContext context) {
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return textScale > 1.3 ? _expandedHeight : _height;
  }

  @override
  ConsumerState<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends ConsumerState<MiniPlayer> {
  bool _surfaceOpen = false;

  void _ensureSurface() {
    if (_surfaceOpen) return;
    _surfaceOpen = true;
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
    unawaited(widget.controller.expand());
  }

  Future<void> _closeSurface() async {
    await widget.controller.collapse();
    if (!mounted || !_surfaceOpen) return;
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
      availableHeight: MediaQuery.sizeOf(context).height,
    );
  }

  void _onPointerUp(PointerUpEvent event) {
    if (!_dragging) return;
    _dragging = false;
    final bool shouldExpand =
        widget.controller.progress > 0.3 || _verticalVelocity < -500;
    if (shouldExpand) {
      unawaited(widget.controller.expand());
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

    return PlaybackCoverScope(
      child: Builder(
        builder: (BuildContext context) {
          final theme = M3ETheme.of(context);
          final l10n = AppLocalizations.of(context);
          final isPlaying = ref.watch(
            playerProvider.select((state) => state.isPlaying),
          );
          final isPreview = ref.watch(
            playerProvider.select((state) => state.isPreview),
          );
          final cover = ref.watch(playbackCoverProvider).value;
          final notifier = ref.read(playerProvider.notifier);
          final background = playbackPanelBackground(theme, cover);
          final foreground = cover == null
              ? theme.colorScheme.onSurface
              : theme.colorScheme.onSecondaryContainer;
          final double height = MiniPlayer.resolvedHeight(context);

          final Widget shelf = Semantics(
            container: true,
            explicitChildNodes: true,
            button: true,
            label: l10n.nowPlaying,
            onTap: _openPlayer,
            child: Material(
              color: background,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: const Radius.circular(AppRadii.xl),
                  bottom: const Radius.circular(AppRadii.xs),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: height,
                child: Column(
                  children: <Widget>[
                    _ShelfGrabber(color: foreground.withValues(alpha: 0.38)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: Row(
                          children: <Widget>[
                            _MiniCover(cover: cover),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typeScale.titleSmall.copyWith(
                                      color: foreground,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    isPreview
                                        ? '${track.artist} · 试听'
                                        : track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typeScale.bodySmall.copyWith(
                                      color: foreground.withValues(alpha: 0.8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            M3EIconButton(
                              variant: M3EIconButtonVariant.standard,
                              size: M3EIconButtonSize.sm,
                              icon: Icon(
                                M3EIcons.skip_previous,
                                color: foreground,
                              ),
                              semanticLabel: l10n.previousTrack,
                              onPressed: notifier.prev,
                            ),
                            _ShapePlayPauseButton(
                              isPlaying: isPlaying,
                              semanticLabel: isPlaying ? l10n.pause : l10n.play,
                              onPressed: notifier.toggle,
                            ),
                            M3EIconButton(
                              variant: M3EIconButtonVariant.standard,
                              size: M3EIconButtonSize.sm,
                              icon: Icon(M3EIcons.skip_next, color: foreground),
                              semanticLabel: l10n.nextTrack,
                              onPressed: notifier.next,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _MiniProgress(color: foreground),
                  ],
                ),
              ),
            ),
          );

          return Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: MiniPlayer._horizontalMargin,
            ),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerUp,
              onPointerCancel: _onPointerCancel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openPlayer,
                child: shelf,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ShelfGrabber extends StatelessWidget {
  const _ShelfGrabber({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpacing.sm,
      child: Center(
        child: Container(
          width: AppSpacing.xxl,
          height: AppSpacing.xs,
          decoration: BoxDecoration(
            color: color,
            borderRadius: AppRadii.fullAll,
          ),
        ),
      ),
    );
  }
}

class _MiniProgress extends ConsumerWidget {
  const _MiniProgress({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final double progress = ref.watch(
      playerProvider.select((state) {
        final int total = state.duration.inMilliseconds;
        if (total <= 0) return 0.0;
        return (state.position.inMilliseconds / total).clamp(0.0, 1.0);
      }),
    );
    final scheme = M3ETheme.of(context).colorScheme;

    return Semantics(
      label: '播放进度',
      value: '${(progress * 100).round()}%',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        child: ClipRRect(
          borderRadius: AppRadii.fullAll,
          child: SizedBox(
            height: AppSpacing.xxs,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                ColoredBox(color: color.withValues(alpha: 0.18)),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: ColoredBox(color: scheme.primary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Play/pause control whose background morphs between a circle and a
/// nine-sided cookie shape. Phase 1 停止持续旋转，只保留一次状态 morph。
class _ShapePlayPauseButton extends StatefulWidget {
  const _ShapePlayPauseButton({
    required this.isPlaying,
    required this.semanticLabel,
    required this.onPressed,
  });

  final bool isPlaying;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  State<_ShapePlayPauseButton> createState() => _ShapePlayPauseButtonState();
}

class _ShapePlayPauseButtonState extends State<_ShapePlayPauseButton>
    with SingleTickerProviderStateMixin {
  static const double _shapeSize = 40;
  static const double _buttonSize = 48;

  late final AnimationController _morphController;
  late final Morph _morph;

  @override
  void initState() {
    super.initState();
    _morph = Morph(
      M3EShapeKind.circle.polygon,
      M3EShapeKind.cookie9Sided.polygon,
    );
    _morphController = AnimationController(
      vsync: this,
      duration: AppMotion.standard,
      value: widget.isPlaying ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(covariant _ShapePlayPauseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying == oldWidget.isPlaying) return;

    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _morphController.value = widget.isPlaying ? 1 : 0;
      return;
    }
    if (widget.isPlaying) {
      _morphController.forward();
    } else {
      _morphController.reverse();
    }
  }

  @override
  void dispose() {
    _morphController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          M3EHaptics.trigger(M3EHapticFeedback.light);
          widget.onPressed();
        },
        child: SizedBox.square(
          dimension: _buttonSize,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              AnimatedBuilder(
                animation: _morphController,
                builder: (BuildContext context, Widget? child) {
                  final double progress = Curves.easeInOutCubic.transform(
                    _morphController.value,
                  );
                  return SizedBox.square(
                    dimension: _shapeSize,
                    child: CustomPaint(
                      painter: _MorphShapePainter(
                        morph: _morph,
                        progress: progress,
                        color: scheme.primary,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
              Icon(
                widget.isPlaying ? M3EIcons.pause : M3EIcons.play_arrow,
                size: 22,
                color: scheme.onPrimary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MorphShapePainter extends CustomPainter {
  const _MorphShapePainter({
    required this.morph,
    required this.progress,
    required this.color,
  });

  final Morph morph;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = morph.toPath(progress: progress);
    final Rect bounds = path.getBounds();
    if (bounds.isEmpty) return;

    final Matrix4 matrix = Matrix4.diagonal3Values(
      size.width / bounds.width,
      size.height / bounds.height,
      1,
    );
    final Path scaledPath = path.transform(matrix.storage);
    final Rect scaledBounds = scaledPath.getBounds();
    final Path centeredPath = scaledPath.shift(
      Offset(size.width / 2, size.height / 2) - scaledBounds.center,
    );

    canvas.drawPath(
      centeredPath,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _MorphShapePainter oldDelegate) {
    return oldDelegate.morph != morph ||
        oldDelegate.progress != progress ||
        oldDelegate.color != color;
  }
}

class _MiniCover extends StatelessWidget {
  const _MiniCover({this.cover});

  final PlaybackCover? cover;

  static const double _size = 56;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bytes = cover?.bytes;
    final hasArt = bytes != null && bytes.isNotEmpty;

    return M3EShapeContainer.cookie4Sided(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      child: hasArt
          ? Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
          : ColoredBox(
              color: scheme.secondaryContainer,
              child: Icon(
                M3EIcons.music_note,
                size: _size * 0.5,
                color: scheme.onSecondaryContainer,
              ),
            ),
    );
  }
}
