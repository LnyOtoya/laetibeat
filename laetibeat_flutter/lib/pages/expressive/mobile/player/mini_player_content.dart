import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../skins/expressive/design/design.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../features/player/cover_provider.dart';
import '../../../../widgets/player/playback_panel.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../skins/expressive/design/theme/cover_shape_settings.dart';

/// MiniPlayer 的视觉内容。
///
/// Shell 正常态和播放器表面展开态共用这一份内容，保证尺寸、封面和
/// 控件状态一致；位置和手势由外层负责。
class MiniPlayerShelf extends ConsumerWidget {
  const MiniPlayerShelf({
    super.key,
    this.onTap,
    this.standalone = false,
    this.showGrabber = true,
  });

  final VoidCallback? onTap;

  /// When true, all four corners use the large radius because no navigation
  /// bar is attached below the shelf.
  final bool standalone;

  /// 桌面底部栏不需要移动端的上拉提示。
  final bool showGrabber;

  static const double height = 80;
  static const double expandedHeight = 96;
  static const double horizontalMargin = AppSpacing.sm;

  /// shelf 高度，含文本放大时的余量。
  static double resolvedHeight(BuildContext context) {
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return textScale > 1.3 ? expandedHeight : height;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          final background = playbackPanelBackground(context, theme, cover);
          final foreground = cover == null
              ? theme.colorScheme.onSurface
              : theme.colorScheme.onSecondaryContainer;
          final double shelfHeight = MiniPlayerShelf.resolvedHeight(context);

          return Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: MiniPlayerShelf.horizontalMargin,
            ),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              button: onTap != null,
              label: onTap == null ? null : l10n.nowPlaying,
              onTap: onTap,
              child: Material(
                color: background,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    top: const Radius.circular(AppRadii.xl),
                    bottom: Radius.circular(
                      standalone ? AppRadii.xl : AppRadii.xs,
                    ),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: shelfHeight,
                  child: Column(
                    children: <Widget>[
                      if (showGrabber)
                        _ShelfGrabber(
                          color: foreground.withValues(alpha: 0.38),
                        ),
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
                                      style: theme.typeScale.titleSmall
                                          .copyWith(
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
                                        color: foreground.withValues(
                                          alpha: 0.8,
                                        ),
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
                                semanticLabel: isPlaying
                                    ? l10n.pause
                                    : l10n.play,
                                onPressed: notifier.toggle,
                              ),
                              M3EIconButton(
                                variant: M3EIconButtonVariant.standard,
                                size: M3EIconButtonSize.sm,
                                icon: Icon(
                                  M3EIcons.skip_next,
                                  color: foreground,
                                ),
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
/// nine-sided cookie shape. 播放时形状持续自转，内部 icon 保持正向。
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
    with TickerProviderStateMixin {
  static const Duration _rotationDuration = Duration(seconds: 8);
  static const double _shapeSize = 40;
  static const double _buttonSize = 48;

  late final AnimationController _morphController;
  late final AnimationController _rotationController;
  late final Morph _morph;
  bool _reduceMotion = false;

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
    _rotationController = AnimationController(
      vsync: this,
      duration: _rotationDuration,
    );
    if (widget.isPlaying) {
      _rotationController.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion == _reduceMotion) return;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _rotationController.stop();
      _morphController.value = widget.isPlaying ? 1 : 0;
      return;
    }
    if (widget.isPlaying) {
      _rotationController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _ShapePlayPauseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying == oldWidget.isPlaying) return;

    if (_reduceMotion) {
      _rotationController.stop();
      _morphController.value = widget.isPlaying ? 1 : 0;
      return;
    }
    if (widget.isPlaying) {
      _morphController.forward();
      _rotationController.repeat();
    } else {
      _morphController.reverse();
      _rotationController.stop();
    }
  }

  @override
  void dispose() {
    _morphController.dispose();
    _rotationController.dispose();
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
                animation: Listenable.merge(<Listenable>[
                  _morphController,
                  _rotationController,
                ]),
                builder: (BuildContext context, Widget? child) {
                  final double progress = Curves.easeInOutCubic.transform(
                    _morphController.value,
                  );
                  final double rotation =
                      _rotationController.value * 2 * math.pi;
                  return Transform.rotate(
                    angle: rotation,
                    child: SizedBox.square(
                      dimension: _shapeSize,
                      child: CustomPaint(
                        painter: _MorphShapePainter(
                          morph: _morph,
                          progress: progress,
                          color: scheme.primary,
                        ),
                        child: const SizedBox.expand(),
                      ),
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

class _MiniCover extends ConsumerWidget {
  const _MiniCover({this.cover});

  final PlaybackCover? cover;

  static const double _size = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final shape = ref.watch(coverShapeProvider);
    final bytes = cover?.bytes;
    final hasArt = bytes != null && bytes.isNotEmpty;

    return M3EShapeContainer(
      kind: shape,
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
