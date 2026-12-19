import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_color_utilities/material_color_utilities.dart' as mcu;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import '../../l10n/generated/app_localizations.dart';
import '../../animations.dart';
import '../../skins/expressive/design/theme/artwork_scheme_cache.dart';
import '../../skins/expressive/design/theme/material_you_color.dart';
import '../../features/settings/appearance_color_settings.dart';
import '../../skins/expressive/design/theme/color_palette_settings.dart';
import '../../skins/expressive/design/theme/cover_shape_settings.dart';
import '../../features/library/favorites_provider.dart';
import '../../features/library/music_library_provider.dart';
import '../../features/player/cover_provider.dart';
import '../../features/player/player_provider.dart';
import 'squish_button_row.dart';
import 'lyrics_search_dialog.dart';
import 'lyrics_view.dart';
import 'queue_panel.dart';

//共享播放面板:三个区域(来源区/播放显示区/控制区)
//主页/搜索/音乐库右侧默认显示;全屏页复用同一面板
class PlaybackPanel extends ConsumerStatefulWidget {
  const PlaybackPanel({
    super.key,
    this.fullscreen = false,
    this.onOpenFullscreen,
    this.heroTag,
    this.onOpenQueue,
    this.onOpenSongWiki,
  });

  //是否处于全屏布局
  final bool fullscreen;

  //由桌面/移动页面注入“打开全屏”导航，共享面板不直接创建平台页面
  final VoidCallback? onOpenFullscreen;

  /// Optional shared-element tag for the large artwork.
  final String? heroTag;

  /// Mobile full-screen player 注入：打开第三队列 detent。
  final VoidCallback? onOpenQueue;

  /// 由平台页面注入歌曲百科导航，共享面板不直接依赖移动端路由。
  final ValueChanged<rust.UiTrack>? onOpenSongWiki;

  @override
  ConsumerState<PlaybackPanel> createState() => _PlaybackPanelState();
}

class _PlaybackPanelState extends ConsumerState<PlaybackPanel> {
  /// 宽度低于该值进入紧凑布局(收拢次要控件,适配 Android 竖屏等窄屏)
  static const double _compactBreakpoint = 480.0;

  /// 竖直空间低于该值时(如矮窗口被下方播放队列压缩)退化为可滚动布局,
  /// 避免固定内容超出可用高度导致 RenderFlex 溢出
  static const double _tightHeight = 460.0;

  /// 播放页控制组统一使用的最大宽度：以随机/循环/歌单胶囊为基准。
  static const double _controlMaxWidth = 340.0;

  /// 是否在面板内切换显示歌词。默认 false = 显示封面(播放页);
  /// 按歌词按钮切换为歌词区,再按切回封面。不进入全屏,全屏方案另做。
  bool _showLyrics = false;

  /// 歌词沉浸模式:仅歌词页生效。隐藏底部控制区(上一曲/播放/下一曲、
  /// 循环顺序栏、底部按钮),把释放的高度让给歌词。与全屏播放页状态无关。
  bool _lyricsImmersive = false;

  /// 是否显示播放队列浮层。浮层只覆盖播放面板自身,不弹到窗口底部。
  bool _showQueue = false;

  bool _favoriteBusy = false;

  /// 拖动进度条时的临时值(0..1)。拖动期间只更新本地显示,
  /// 松手后才向引擎 seek,避免远端流被连续 seek 打断。
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final baseTheme = M3ETheme.of(context);
    final player = ref.watch(playerProvider);
    final track = player.current;

    // 切歌时丢弃尚未结束的拖动状态,避免新曲目沿用旧进度
    ref.listen(playerProvider.select((s) => s.current?.id), (prev, next) {
      if (prev != next) _dragValue = null;
    });

    //空态:未播放任何曲目时,按音乐库是否有曲目分两种占位提示(保持全局配色)
    if (track == null) {
      return _emptyState(context, ref, baseTheme, baseTheme.colorScheme);
    }

    final favoriteIdsAsync = switch (track.source) {
      'netease' || 'qq' => ref.watch(onlineLikedSongIdsProvider),
      'opensubsonic' => ref.watch(
        subsonicStarredSongIdsProvider(track.sourceId),
      ),
      _ => null,
    };
    final isFavorite =
        favoriteIdsAsync?.when(
          data: (ids) => ids.contains(_favoriteTrackId(track)),
          loading: () => false,
          error: (error, stackTrace) => false,
        ) ??
        false;

    // 播放页封面取色:仅本页用封面主色派生 ColorScheme 覆盖全局配色,
    // 其余页面保持原有壁纸/主题取色不变。无封面时保持默认配色。
    final coverInfo = ref.watch(playbackCoverProvider).value;
    final paletteStyle = ref.watch(colorPaletteStyleProvider);
    final intensity = ref.watch(appThemeIntensityProvider);
    final bool insideAccentCanvas =
        PlaybackAccentColors.maybeOf(context)?.background != null;
    final scopedTheme = insideAccentCanvas || coverInfo == null
        ? baseTheme
        : baseTheme.withColorScheme(
            _playbackCoverScheme(
              coverInfo,
              brightness: baseTheme.colorScheme.brightness,
              paletteStyle: paletteStyle,
              intensity: intensity,
            ),
          );

    // 用 M3ETheme 本地覆盖 ColorScheme,使子树里所有 M3E 组件都吃到封面配色;
    // 在 Builder 内重读 theme,让文字/图标/组件统一走封面派生配色。
    return M3ETheme(
      data: scopedTheme,
      child: Builder(
        builder: (inner) {
          final theme = M3ETheme.of(inner);
          final scheme = theme.colorScheme;
          final bytes = coverInfo?.bytes;

          // 流式自适应:不再对整棵子树做 Transform.scale 光栅缩放(那是文字/圆角
          // 出现锯齿的根因)。窗口变化只靠 Flex 重新排版:封面用 Expanded+AspectRatio(1)
          // 永远保持正方形,高度余量被 Expanded 吸收;文字/图标/圆角始终原生像素渲染。
          return LayoutBuilder(
            builder: (context, c) {
              // 窄屏(如 Android 竖屏)进入紧凑模式:收紧留白,把空间让给封面
              final compact = c.maxWidth < _compactBreakpoint;
              final hPad = compact ? theme.spacing.lg : theme.spacing.xl;
              final vPad = compact ? theme.spacing.md : theme.spacing.lg;

              // 面板主体:矮窗口退化为可滚动,否则用 Expanded 流式填充
              Widget body() {
                // 竖直空间极小(矮窗口被下方队列压缩):退化为可滚动布局,保证不溢出
                if (c.maxHeight < _tightHeight) {
                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: hPad,
                      vertical: vPad,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 封面/歌词区:封面向上滑出淡出,歌词平滑进入(反向亦然)。
                        // 来源区已移除,主区域直接占用顶部空间;
                        // 沉浸模式下底部控件再收起,歌词进一步扩展。
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            begin: 0.45,
                            end: _lyricsImmersive
                                ? 0.82
                                : (_showLyrics ? 0.65 : 0.45),
                          ),
                          duration: kSectionAnimDuration,
                          curve: kSectionAnimCurve,
                          builder: (context, factor, child) => ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: c.maxHeight * factor,
                            ),
                            child: child,
                          ),
                          child: _mainArea(theme, bytes),
                        ),
                        SizedBox(
                          height: compact
                              ? theme.spacing.lg
                              : theme.spacing.xxl,
                        ),
                        _controlWidth(
                          _infoRow(context, theme, track, bytes, isFavorite),
                        ),
                        SizedBox(
                          height: compact
                              ? theme.spacing.lg
                              : theme.spacing.xxl,
                        ),
                        _controlWidth(
                          _controlRegion(
                            context,
                            theme,
                            scheme,
                            player,
                            ref,
                            compact: compact,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // 常规流式填充布局:封面 Expanded 吸收所有高度余量,
                // AspectRatio(1) 保证正方形、不拉伸,文字/图标始终原生像素渲染
                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: hPad,
                    vertical: vPad,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _mainArea(theme, bytes)),
                      // 信息行距离控制区: 间距稍大
                      SizedBox(
                        height: compact ? theme.spacing.lg : theme.spacing.xxl,
                      ),
                      _controlWidth(
                        _infoRow(context, theme, track, bytes, isFavorite),
                      ),
                      SizedBox(
                        height: compact ? theme.spacing.lg : theme.spacing.xxl,
                      ),
                      _controlWidth(
                        _controlRegion(
                          context,
                          theme,
                          scheme,
                          player,
                          ref,
                          compact: compact,
                        ),
                      ),
                    ],
                  ),
                );
              }

              final content = body();

              // 队列浮层只覆盖播放面板自身(右侧播放区或全屏面板),
              // 不弹到整个窗口底部。
              return Stack(
                fit: StackFit.expand,
                children: [
                  content,
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: M3EDimensions.borderRadiusMedium,
                      child: AnimatedSwitcher(
                        duration: kSectionAnimDuration,
                        switchInCurve: kSectionAnimCurve,
                        switchOutCurve: kSectionAnimCurve,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.06),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: _showQueue
                            ? _queueOverlay(theme, scheme)
                            : const SizedBox.shrink(
                                key: ValueKey('queue-closed'),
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

  //空态占位:音乐库为空 => 引导扫描;有曲目未播放 => '未在播放'提示
  Widget _emptyState(
    BuildContext context,
    WidgetRef ref,
    M3EThemeData theme,
    M3EColorScheme scheme,
  ) {
    final l10n = AppLocalizations.of(context);
    final lib = ref.watch(musicLibraryProvider).value;
    final empty = lib == null || lib.tracks.isEmpty;
    final icon = empty ? M3EIcons.music_off : M3EIcons.play_circle_outline;
    final title = empty ? l10n.musicLibraryEmpty : l10n.nothingPlaying;
    final subtitle = empty ? l10n.goToSettingsScan : l10n.chooseSongToPlay;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 96,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          SizedBox(height: theme.spacing.lg),
          Text(title, style: theme.typeScale.titleMedium),
          SizedBox(height: theme.spacing.xs),
          Text(
            subtitle,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // 主内容区:大封面与歌词共用同一块区域,切换时封面向上滑出淡出、
  // 歌词淡入;反向切换时动画自动倒放。两者用同一时长/曲线保持节奏一致。
  Widget _mainArea(M3EThemeData theme, Uint8List? bytes) {
    final duration = kSectionAnimDuration;
    final curve = kSectionAnimCurve;
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: curve,
      switchOutCurve: curve,
      transitionBuilder: (child, animation) {
        final isLyrics = child.key == const ValueKey('lyrics');
        // 歌词:从下方轻微上移并淡入;封面:上滑并淡出。
        // AnimatedSwitcher 对退出方使用倒放动画,所以封面 tween 写成
        // begin=上移、end=原位,退出时正好从原位滑向上方。
        final begin = isLyrics ? const Offset(0, 0.05) : const Offset(0, -0.18);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: begin,
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: _showLyrics
          ? const LyricsView(key: ValueKey('lyrics'))
          : LayoutBuilder(
              key: const ValueKey('cover'),
              builder: (context, constraints) {
                // 封面必须保持正方形，M3E shape 才能等比缩放；
                // 去掉来源区后主区域会变高，不能再用 constraints.maxHeight
                // 直接作为封面高度，否则会拉伸形状和图片。
                final double side = math.min(
                  math.min(_controlMaxWidth, constraints.maxWidth),
                  constraints.maxHeight,
                );
                final cover = _cover(theme, bytes: bytes);
                return Center(
                  child: SizedBox.square(
                    dimension: side,
                    child: widget.heroTag == null
                        ? cover
                        : Hero(tag: widget.heroTag!, child: cover),
                  ),
                );
              },
            ),
    );
  }

  /// 将信息行、控制区统一到与随机/循环/歌单胶囊相同的最大宽度。
  Widget _controlWidth(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _controlMaxWidth),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }

  //区域2:信息行 - 左(歌名/歌手)右(全屏/歌词),排在封面下方
  Widget _infoRow(
    BuildContext context,
    M3EThemeData theme,
    rust.UiTrack? track,
    Uint8List? bytes,
    bool isFavorite,
  ) {
    final l10n = AppLocalizations.of(context);
    final showCover = _showLyrics;
    const double coverSize = 44;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              // 歌词态小封面:宽度从 0 平滑展开,图片随后淡入并轻微放大。
              // 用 ClipRect 揭示固定尺寸的图片,避免宽度动画把封面横向压扁。
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: showCover ? 1 : 0),
                duration: kSectionAnimDuration,
                curve: kSectionAnimCurve,
                builder: (context, t, _) {
                  if (t == 0) return const SizedBox.shrink();
                  return ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: t,
                      child: SizedBox(
                        width: coverSize + theme.spacing.md,
                        height: coverSize,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Opacity(
                            opacity: t,
                            child: Transform.scale(
                              scale: 0.88 + 0.12 * t,
                              child: SizedBox(
                                width: coverSize,
                                height: coverSize,
                                child: _cover(theme, bytes: bytes),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track?.title ?? l10n.nothingPlaying,
                      style:
                          (_showLyrics
                                  ? theme.typeScale.headlineSmall
                                  : theme.typeScale.headlineMedium)
                              .copyWith(
                                color: _showLyrics
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: theme.spacing.xs),
                    Text(
                      track == null ? '' : '${track.artist} · ${track.album}',
                      style: theme.typeScale.bodyLarge.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        M3EButtonGroup(
          type: M3EButtonGroupType.connected,
          direction: Axis.horizontal,
          shape: M3EButtonShape.round,
          size: M3EButtonSize.md,
          style: M3EButtonStyle.filled,
          neighborSquish: true,
          expandedRatio: 0.15,
          // 不更新 selectedIndex: 每个格保持未选中渲染,
          // 仅用点击回调做瞬时命令(全屏/歌词),不会恒亮
          onSelectedIndexChanged: (idx) {
            if (idx == 0) {
              if (!_showLyrics &&
                  track != null &&
                  (track.source == 'netease' ||
                      track.source == 'qq' ||
                      track.source == 'opensubsonic')) {
                if (!_favoriteBusy) {
                  unawaited(_toggleTrackFavorite(context, track));
                }
              } else if (_showLyrics) {
                // 歌词页:全屏按钮 = 歌词沉浸模式开关(不进入全屏页)
                setState(() => _lyricsImmersive = !_lyricsImmersive);
              } else if (widget.fullscreen) {
                // 已经处于全屏播放页:直接退出,避免重复 push
                Navigator.of(context).maybePop();
              } else {
                // 播放页(封面):由外层页面决定如何进入全屏
                widget.onOpenFullscreen?.call();
              }
            }
            if (idx == 1) {
              // 歌词按钮:在面板内切换封面/歌词,不进入全屏
              setState(() {
                _showLyrics = !_showLyrics;
                // 返回普通播放页时退出沉浸模式,避免隐藏状态残留
                if (!_showLyrics) _lyricsImmersive = false;
              });
            }
          },
          actions: [
            M3EButtonGroupAction(
              icon: Icon(
                !_showLyrics &&
                        track != null &&
                        (track.source == 'netease' ||
                            track.source == 'qq' ||
                            track.source == 'opensubsonic')
                    ? (isFavorite
                          ? M3EIcons.favorite
                          : M3EIcons.favorite_border)
                    : widget.fullscreen && !_showLyrics
                    ? M3EIcons.fullscreen_exit
                    : M3EIcons.fullscreen,
                color:
                    !_showLyrics &&
                        track != null &&
                        (track.source == 'netease' ||
                            track.source == 'qq' ||
                            track.source == 'opensubsonic')
                    ? (isFavorite
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant)
                    : null,
              ),
              semanticLabel:
                  !_showLyrics &&
                      track != null &&
                      (track.source == 'netease' ||
                          track.source == 'qq' ||
                          track.source == 'opensubsonic')
                  ? (isFavorite
                        ? l10n.removeFromFavorites
                        : l10n.addToFavorites)
                  : widget.fullscreen && !_showLyrics
                  ? l10n.exitFullScreen
                  : l10n.fullScreen,
              tooltip:
                  !_showLyrics &&
                      track != null &&
                      (track.source == 'netease' ||
                          track.source == 'qq' ||
                          track.source == 'opensubsonic')
                  ? (isFavorite
                        ? l10n.removeFromFavorites
                        : l10n.addToFavorites)
                  : widget.fullscreen && !_showLyrics
                  ? l10n.exitFullScreen
                  : l10n.fullScreen,
            ),
            M3EButtonGroupAction(
              icon: const Icon(M3EIcons.lyrics),
              semanticLabel: l10n.lyrics,
              tooltip: l10n.lyrics,
            ),
          ],
        ),
      ],
    );
  }

  String _favoriteTrackId(rust.UiTrack track) {
    final prefix = '${track.source}:';
    if ((track.source == 'netease' || track.source == 'qq') &&
        track.id.startsWith(prefix)) {
      return track.id.substring(prefix.length);
    }
    return track.id;
  }

  Future<void> _toggleTrackFavorite(
    BuildContext context,
    rust.UiTrack track,
  ) async {
    setState(() => _favoriteBusy = true);
    try {
      if (track.source == 'netease' || track.source == 'qq') {
        await ref
            .read(libraryFavoriteActionsProvider)
            .toggleOnlineSong(
              _favoriteTrackId(track),
              source: track.source,
            );
      } else {
        await ref
            .read(libraryFavoriteActionsProvider)
            .toggleSubsonicSong(track.sourceId, _favoriteTrackId(track));
      }
    } catch (error) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n.favoriteUpdateFailed}: $error')),
      );
    } finally {
      if (context.mounted) setState(() => _favoriteBusy = false);
    }
  }

  //封面:自控圆角(比M3EShapeContainer.square默认radius更小)。
  //有封面字节则铺满显示 Image.memory,无封面回退占位音符图标(按边长比例)
  Widget _cover(M3EThemeData theme, {Uint8List? bytes}) {
    final scheme = theme.colorScheme;
    final hasArt = bytes != null && bytes.isNotEmpty;
    final shape = ref.watch(coverShapeProvider);
    return M3EShapeContainer(
      kind: shape,
      clipBehavior: Clip.antiAlias,
      child: ColoredBox(
        color: scheme.secondaryContainer,
        child: hasArt
            ? Image.memory(
                bytes,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                gaplessPlayback: true,
              )
            : LayoutBuilder(
                builder: (context, c) => Center(
                  child: Icon(
                    M3EIcons.music_note,
                    size: c.maxWidth * 0.4,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
      ),
    );
  }

  //区域3:控制区 - 进度条+时长 / 上一首播放暂停下一首 / 底部按钮组+菜单
  //紧凑模式下隐藏底部次要按钮行(播放列表/随机/顺序),收进三点菜单
  Widget _controlRegion(
    BuildContext context,
    M3EThemeData theme,
    M3EColorScheme scheme,
    PlayerState player,
    WidgetRef ref, {
    bool compact = false,
  }) {
    final total = player.duration.inMilliseconds;
    final value = total > 0
        ? (player.position.inMilliseconds / total).clamp(0.0, 1.0)
        : 0.0;
    // 拖动中优先展示拖动位置,松手后再回到引擎真实进度
    final sliderValue = _dragValue ?? value;
    final displayPosition = _dragValue == null
        ? player.position
        : Duration(milliseconds: (_dragValue! * total).round());
    final notifier = ref.read(playerProvider.notifier);
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        //拖拽进度条:播放时wavy曲线,暂停/未播放时为直线continuous
        if (player.isPlaying)
          M3ESlider.wavy(
            value: sliderValue,
            trackThickness: 12,
            onChanged: (v) => setState(() => _dragValue = v),
            onChangeEnd: (v) => _commitSeek(notifier, v, total),
          )
        else
          M3ESlider(
            value: sliderValue,
            trackThickness: 12,
            onChanged: (v) => setState(() => _dragValue = v),
            onChangeEnd: (v) => _commitSeek(notifier, v, total),
          ),
        //时长
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_fmt(displayPosition), style: theme.typeScale.labelMedium),
            Text(_fmt(player.duration), style: theme.typeScale.labelMedium),
          ],
        ),
        // 沉浸模式下,以下三块(切歌 / 循环顺序 / 底部按钮)整体向下滑出
        // 并收起布局高度,释放的空间交给上方歌词区。
        _collapsibleControls(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: theme.spacing.md),
              //上一首 / 播放暂停 / 下一首 - 横向内边距已由全页统一 Padding 提供
              //复刻 neighbor-squish 效果;内部用 FittedBox 兜底窄屏不横向溢出
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _controlMaxWidth),
                  child: SquishButtonRow(
                    isPlaying: player.isPlaying,
                    previousEnabled: player.queue.isNotEmpty,
                    toggleEnabled: player.current != null,
                    nextEnabled: player.queue.isNotEmpty,
                    onPrevious: notifier.prev,
                    onToggle: notifier.toggle,
                    onNext: notifier.next,
                    roundBase: _showLyrics ? 80 : 86,
                    buttonHeight: _showLyrics ? 80 : 88,
                    useDarkSurface:
                        scheme.brightness == Brightness.dark &&
                        PlaybackAccentColors.maybeOf(context)?.background !=
                            null,
                  ),
                ),
              ),
              SizedBox(height: theme.spacing.md),
              //第一行:随机 / 重复(单曲-列表循环切换) / 添加到歌单(仅图标,逻辑未接入)
              //受控 multiSelect 表达: selectedIndices 含 0=随机开, 含 1=循环开;
              //中间按钮 icon 依 repeatMode 动态切换(repeat_one=单曲, repeat=列表)
              Center(
                // ConstrainedBox 让 connected 组不铺满表面,而收缩到固定宽度
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Container(
                    padding: EdgeInsets.all(theme.spacing.sm),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      // 超大圆角值:左右两侧呈完美半圆(胶囊形)
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: M3EButtonGroup(
                      type: M3EButtonGroupType.connected,
                      direction: Axis.horizontal,
                      shape: M3EButtonShape.round,
                      size: M3EButtonSize.md,
                      style: M3EButtonStyle.tonal,
                      density: M3EButtonGroupDensity.regular,
                      neighborSquish: false,
                      overflow: M3EButtonGroupOverflow.scroll,
                      // overflow: M3EButtonGroupOverflow.experimentalPaging,
                      haptic: M3EHapticFeedback.light,
                      selectionRequired: false,
                      multiSelect: true,
                      selectedIndices: {
                        if (player.shuffle) 0,
                        if (player.repeatMode != PlaybackRepeatMode.off) 1,
                      },
                      onSelectedIndicesChanged: (indices) {
                        //动作1: 随机开关
                        if (indices.contains(0) != player.shuffle) {
                          notifier.toggleShuffle();
                        }
                        //动作2: 重复模式轮换(每次点击都轮换,不管是否已在选中)
                        if (indices.contains(1) !=
                            (player.repeatMode != PlaybackRepeatMode.off)) {
                          notifier.cycleRepeat();
                        }
                        //动作3: 添加到歌单 - 仅图标,暂无逻辑
                      },
                      actions: [
                        M3EButtonGroupAction(
                          icon: const Icon(M3EIcons.shuffle),
                          selectedIcon: const Icon(M3EIcons.shuffle),
                          // label 缺省即纯 icon
                          semanticLabel: l10n.shufflePlayback,
                          tooltip: l10n.shufflePlayback,
                        ),
                        M3EButtonGroupAction(
                          icon: Icon(
                            player.repeatMode == PlaybackRepeatMode.single
                                ? M3EIcons.repeat_one
                                : M3EIcons.repeat,
                          ),
                          selectedIcon: Icon(
                            player.repeatMode == PlaybackRepeatMode.single
                                ? M3EIcons.repeat_one
                                : M3EIcons.repeat,
                          ),
                          // label 缺省即纯 icon
                          semanticLabel: l10n.repeatPlayback,
                          tooltip: l10n.repeatPlayback,
                        ),
                        if (_showLyrics)
                          M3EButtonGroupAction(
                            icon: const Icon(M3EIcons.playlist_add),
                            // label 缺省即纯 icon
                            semanticLabel: l10n.addToPlaylist,
                            tooltip: l10n.addToPlaylist,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: theme.spacing.md),
              //第二行:左侧播放队列 + 右侧三点菜单(均文字+图标, sm 方形规格)
              //队列按钮不做 compact 隐藏,小窗口也始终保留(入口固定可见)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _controlMaxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      M3EButton(
                        key: const ValueKey<String>('player_queue_button'),
                        size: M3EButtonSize.sm,
                        isSelected: false,
                        icon: Icon(
                          M3EIcons.playlist_play,
                          color: scheme.onSurfaceVariant,
                        ),
                        label: Text(
                          l10n.queueButton,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        style: M3EButtonStyle.filled,
                        shape: M3EButtonShape.square,
                        onPressed: () {
                          if (widget.onOpenQueue != null) {
                            widget.onOpenQueue!();
                            return;
                          }
                          setState(() => _showQueue = !_showQueue);
                        },
                      ),
                      _moreMenu(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 歌词沉浸模式:把底部三块控件整体向下滑出并收起布局高度。
  /// 用 Align.heightFactor 收缩高度(随 Column 重排向下移动),
  /// ClipRect 剪裁溢出,因此既能下滑又真正释放空间
  /// (不是仅用 Transform 把控件绘到屏幕外、仍占着原来的空白)。
  Widget _collapsibleControls(Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1, end: _lyricsImmersive ? 0 : 1),
      duration: kSectionAnimDuration,
      curve: kSectionAnimCurve,
      builder: (context, t, child) {
        if (t == 0) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t,
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  // -------------------------------------------------------------------------
  // 播放队列浮层
  // -------------------------------------------------------------------------

  /// 桌面/侧栏使用面板内浮层；移动全屏页通过 onOpenQueue 进入队列 detent。
  Widget _queueOverlay(M3EThemeData theme, M3EColorScheme scheme) {
    return GestureDetector(
      key: const ValueKey('queue-open'),
      behavior: HitTestBehavior.opaque,
      onTap: _closeQueue,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: scheme.scrim.withValues(alpha: 0.22)),
          Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: FractionallySizedBox(
                heightFactor: 0.68,
                widthFactor: 1,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    theme.spacing.md,
                    0,
                    theme.spacing.md,
                    theme.spacing.md,
                  ),
                  child: QueuePanel(onClose: _closeQueue),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _closeQueue() {
    if (_showQueue) {
      setState(() => _showQueue = false);
    }
  }

  //竖向三点菜单
  Widget _moreMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = M3ETheme.of(context).colorScheme;
    final track = ref.read(playerProvider).current;
    return M3EMenu.entries(
      position: M3EMenuAnchorPosition.bottomEnd,
      entries: [
        M3EMenuEntry(label: l10n.addToQueue),
        if (track != null &&
            track.source == 'netease' &&
            widget.onOpenSongWiki != null)
          M3EMenuEntry(
            label: '歌曲百科',
            onPressed: () => widget.onOpenSongWiki!(track),
          ),
        M3EMenuEntry(
          label: l10n.searchLyrics,
          onPressed: () {
            final track = ref.read(playerProvider).current;
            if (track != null) {
              showLyricsSearchDialog(context, ref, track);
            }
          },
        ),
        M3EMenuEntry(
          label: _showLyrics ? l10n.hideLyrics : l10n.showLyrics,
          onPressed: () => setState(() {
            _showLyrics = !_showLyrics;
            // 收起歌词即返回普通播放页,同步退出沉浸模式
            if (!_showLyrics) _lyricsImmersive = false;
          }),
        ),
      ],
      anchorBuilder: (context, open) => M3EButton(
        size: M3EButtonSize.sm,
        isSelected: false,
        icon: Icon(M3EIcons.more_vert, color: scheme.onSurfaceVariant),
        label: Text(
          l10n.more,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        style: M3EButtonStyle.filled,
        shape: M3EButtonShape.square,
        onPressed: open,
      ),
    );
  }

  /// 松手后才真正 seek;拖动过程中只改本地显示值
  void _commitSeek(PlayerNotifier notifier, double value, int totalMs) {
    // 以本地拖动值为准,避免拖拽最后一帧的回调值尚未同步
    final target = _dragValue ?? value;
    setState(() => _dragValue = null);
    notifier.seek(Duration(milliseconds: (target * totalMs).round()));
  }

  static String _fmt(Duration d) {
    final totalMinutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (totalMinutes < 60) {
      return '${totalMinutes.toString().padLeft(2, '0')}:$seconds';
    }
    final hours = totalMinutes ~/ 60;
    final minutes = (totalMinutes % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
}

//播放页封面取色作用域:把封面主色派生的 ColorScheme 注入子树,让"外层容器
//(侧栏播放区外壳/全屏页 Scaffold)与播放面板"共用同一套封面配色。
//内部用 M3ETheme 本地覆盖,子树里的 M3E 组件统一走封面配色。
//无封面(未播放/无内嵌图)时保持全局配色,背景回退 surface。
class PlaybackCoverScope extends ConsumerWidget {
  const PlaybackCoverScope({
    super.key,
    required this.child,
    this.accentCanvas = false,
  });

  final Widget child;
  final bool accentCanvas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baseTheme = M3ETheme.of(context);
    final coverInfo = ref.watch(playbackCoverProvider).value;
    final paletteStyle = ref.watch(colorPaletteStyleProvider);
    final intensity = ref.watch(appThemeIntensityProvider);

    M3EColorScheme? coverScheme;
    Color? accentBg;
    Color? accentFg;
    if (coverInfo != null) {
      coverScheme = _playbackCoverScheme(
        coverInfo,
        brightness: baseTheme.colorScheme.brightness,
        paletteStyle: paletteStyle,
        intensity: intensity,
      );
      if (accentCanvas) {
        final Brightness brightness = baseTheme.colorScheme.brightness;
        final bool monochromeCover =
            coverInfo.isMonochrome ||
            (paletteStyle.variant == null &&
                MaterialYouColorScheme.artworkVariantForSeed(
                      coverInfo.coverColor,
                    ) ==
                    AppColorVariant.monochrome);
        if (monochromeCover) {
          // Match Rhythm: monochrome artwork uses a neutral accent canvas,
          // not SchemeMonochrome.primary (light primary is pure black).
          accentBg = brightness == Brightness.dark
              ? const Color(0xFF1E1E1E)
              : const Color(0xFFE5E5E5);
          accentFg = brightness == Brightness.dark
              ? const Color(0xFFFFFFFF)
              : const Color(0xFF000000);
        } else {
          // Avoid pure black/white accent backgrounds even for colorful art.
          // Dark mode must stay on a low tone instead of reusing the light
          // clamp range (dark Material schemes expose a light primary tone).
          final hct = mcu.Hct.fromInt(coverScheme.primary.toARGB32());
          final double tone = brightness == Brightness.dark
              ? hct.tone.clamp(18.0, 34.0)
              : hct.tone.clamp(24.0, 76.0);
          accentBg = Color(mcu.Hct.from(hct.hue, hct.chroma, tone).toInt());
          accentFg = brightness == Brightness.dark
              ? const Color(0xFFFFFFFF)
              : accentBg.computeLuminance() > 0.5
              ? const Color(0xFF000000)
              : const Color(0xFFFFFFFF);
        }
        coverScheme = _accentCanvasScheme(
          coverScheme,
          background: accentBg,
          foreground: accentFg,
        );
      }
    }

    final targetScheme = coverScheme ?? baseTheme.colorScheme;
    final schemeKey = Object.hash(
      coverInfo?.bytes,
      coverInfo?.coverColor,
      coverInfo?.isMonochrome,
      baseTheme.colorScheme.brightness,
      paletteStyle,
      intensity,
      accentCanvas,
      identityHashCode(baseTheme.colorScheme),
    );
    return _AnimatedPlaybackTheme(
      baseTheme: baseTheme,
      target: targetScheme,
      schemeKey: schemeKey,
      accentCanvas: accentCanvas && coverInfo != null,
      child: child,
    );
  }
}

/// Interpolates the cover-derived theme over ~380ms so switching tracks does
/// not snap the whole playback surface to a new palette in one frame.
class _AnimatedPlaybackTheme extends StatefulWidget {
  const _AnimatedPlaybackTheme({
    required this.baseTheme,
    required this.target,
    required this.schemeKey,
    required this.accentCanvas,
    required this.child,
  });

  final M3EThemeData baseTheme;
  final M3EColorScheme target;
  final Object schemeKey;
  final bool accentCanvas;
  final Widget child;

  @override
  State<_AnimatedPlaybackTheme> createState() => _AnimatedPlaybackThemeState();
}

class _AnimatedPlaybackThemeState extends State<_AnimatedPlaybackTheme>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 380);

  late M3EColorScheme _from;
  late M3EColorScheme _to;
  late M3EColorSchemeTween _tween;
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _from = widget.target;
    _to = widget.target;
    _tween = M3EColorSchemeTween(begin: _from, end: _to);
    _controller = AnimationController(vsync: this, duration: _duration);
    _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant _AnimatedPlaybackTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.schemeKey == widget.schemeKey) return;
    _from = _currentScheme;
    _to = widget.target;
    _tween = M3EColorSchemeTween(begin: _from, end: _to);
    _controller.forward(from: 0);
  }

  M3EColorScheme get _currentScheme {
    return _tween.transform(Curves.easeInOutCubic.transform(_controller.value));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final M3EColorScheme scheme = _currentScheme;
        final themed = M3ETheme(
          data: widget.baseTheme.withColorScheme(scheme),
          child: child!,
        );
        // Always install a boundary. A nested regular scope (MiniPlayer /
        // desktop panel) must not inherit an ancestor accent canvas.
        return PlaybackAccentColors(
          background: widget.accentCanvas ? scheme.surface : null,
          foreground: widget.accentCanvas ? scheme.onSurface : null,
          child: themed,
        );
      },
    );
  }
}

/// Accent canvas colors used by the full-screen player. Widgets can read the
/// exact background/foreground while the M3E roles below are remapped for
/// contrast on top of the artwork primary color.
class PlaybackAccentColors extends InheritedWidget {
  const PlaybackAccentColors({
    super.key,
    required this.background,
    required this.foreground,
    required super.child,
  });

  final Color? background;
  final Color? foreground;

  static PlaybackAccentColors? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<PlaybackAccentColors>();
  }

  @override
  bool updateShouldNotify(PlaybackAccentColors oldWidget) {
    return background != oldWidget.background ||
        foreground != oldWidget.foreground;
  }
}

/// Remaps the artwork scheme onto an accent canvas: primary becomes the
/// foreground and surface containers become readable blends over the artwork
/// primary background. Selection-style M3E buttons use `surfaceContainer` or
/// `secondaryContainer` as their unselected fill, so those layers need enough
/// separation from the vivid surface to remain visible.
M3EColorScheme _accentCanvasScheme(
  M3EColorScheme base, {
  Color? background,
  Color? foreground,
}) {
  final Color bg = background ?? base.primary;
  final Color fg = foreground ?? base.onPrimary;
  Color blend(double alpha) =>
      Color.alphaBlend(fg.withValues(alpha: alpha), bg);
  return base.copyWith(
    primary: fg,
    onPrimary: bg,
    primaryContainer: blend(0.22),
    onPrimaryContainer: fg,
    secondary: fg,
    onSecondary: bg,
    secondaryContainer: blend(0.18),
    onSecondaryContainer: fg,
    tertiary: fg,
    onTertiary: bg,
    tertiaryContainer: blend(0.26),
    onTertiaryContainer: fg,
    surface: bg,
    onSurface: fg,
    onSurfaceVariant: blend(0.76),
    surfaceContainerLowest: bg,
    surfaceContainerLow: blend(0.08),
    surfaceContainer: blend(0.14),
    surfaceContainerHigh: blend(0.20),
    surfaceContainerHighest: blend(0.26),
    surfaceDim: bg,
    surfaceBright: blend(0.22),
    inverseSurface: fg,
    onInverseSurface: bg,
    inversePrimary: bg,
    outline: blend(0.50),
    outlineVariant: blend(0.30),
    surfaceTint: fg,
    emphasis: fg,
    onEmphasis: bg,
    surfaceStrong: blend(0.24),
    onSurfaceStrong: fg,
    outlineStrong: blend(0.60),
  );
}

M3EColorScheme _playbackCoverScheme(
  PlaybackCover cover, {
  required Brightness brightness,
  required AppColorPaletteStyle paletteStyle,
  required AppThemeIntensity intensity,
}) {
  final key = Object.hash(
    cover.coverColor,
    cover.isMonochrome,
    brightness,
    paletteStyle,
    intensity,
  );
  return ArtworkSchemeCache.instance.resolve(
    key,
    () => MaterialYouColorScheme.expressiveSurfaces(
      MaterialYouColorScheme.fromSeed(
        cover.coverColor,
        brightness: brightness,
        variant:
            paletteStyle.variant ??
            MaterialYouColorScheme.artworkVariantForSeed(cover.coverColor),
        contrastLevel: intensity.contrastLevel,
        chromaMultiplier: intensity.chromaMultiplier,
      ),
    ),
  );
}

/// 播放页"反其道"带色背景:有封面时用 secondaryContainer(柔和明显的封面色相),
/// 无封面回退 surface。供外层容器读取。
Color playbackPanelBackground(
  BuildContext context,
  M3EThemeData theme,
  PlaybackCover? coverInfo,
) {
  final accent = PlaybackAccentColors.maybeOf(context);
  final accentBackground = accent?.background;
  if (accentBackground != null) return accentBackground;
  return coverInfo == null
      ? theme.colorScheme.surface
      : theme.colorScheme.secondaryContainer;
}
