import 'dart:math' as math;

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// SquishButtonRow —— 上一首 / 播放暂停 / 下一首 控制排
///
/// 复刻 material_3_expressive 的 neighbor-squish 效果(内部 M3E 未用作分组,
/// 而是用普通 widget 驱动宽度动画,按钮本体用仓库的 [M3EButton]):
///   growth = 被按按钮自然宽 * expandedRatio * 动画进度
///   被按按钮宽度 += growth
///   中间被按 -> 两侧邻居各 - growth / 2;  边缘被按 -> 唯一邻居 - growth
///
/// 因内部重分配宽度,整排总宽在按压时保持不变,整体居中后两侧间距稳定。
///
/// [haptic] 在按下瞬间触发(与 M3EButtonGroup.haptic 同义),[M3EHapticFeedback.none] 不触发。
class SquishButtonRow extends StatefulWidget {
  const SquishButtonRow({
    super.key,
    this.isPlaying = false,
    this.previousEnabled = true,
    this.toggleEnabled = true,
    this.nextEnabled = true,
    this.onPrevious,
    this.onToggle,
    this.onNext,
    this.expandedRatio = 0.35,
    this.haptic = M3EHapticFeedback.none,
    this.roundBase = 80,
    this.buttonHeight = 80,
    this.useDarkSurface = false,
  });

  /// 播放中(true)时中间按钮显示"暂停"
  final bool isPlaying;

  /// 三个按钮各自是否可交互(禁用时 M3EButton 自动置灰且不可点)
  final bool previousEnabled;
  final bool toggleEnabled;
  final bool nextEnabled;

  final VoidCallback? onPrevious;
  final VoidCallback? onToggle;
  final VoidCallback? onNext;

  /// 被按按钮最大增长率(M3EButtonGroup 默认 0.15)
  final double expandedRatio;

  /// 按压震动反馈强度
  final M3EHapticFeedback haptic;

  /// 两侧圆形按钮的基础宽度。
  final double roundBase;

  /// 整行按钮高度。
  final double buttonHeight;

  /// 深色 Accent Canvas 下使用暗色容器底，而不是高对比前景色底。
  final bool useDarkSurface;

  @override
  State<SquishButtonRow> createState() => _SquishButtonRowState();
}

class _SquishButtonRowState extends State<SquishButtonRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  /// 当前被按住的按钮索引, null 表示没有
  int? _pressed;

  static const double _iconSize = 32.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _enabled(int i) => switch (i) {
    0 => widget.previousEnabled,
    1 => widget.toggleEnabled,
    2 => widget.nextEnabled,
    _ => false,
  };

  void _fire(int i) => switch (i) {
    0 => widget.onPrevious?.call(),
    1 => widget.onToggle?.call(),
    2 => widget.onNext?.call(),
    _ => null,
  };

  // ---- 宽度计算 ----

  double _naturalWidth(
    int i,
    M3EThemeData theme,
    TextStyle labelStyle,
    String playLabel,
  ) {
    switch (i) {
      case 0:
      case 2:
        return widget.roundBase;
      case 1:
        // 胶囊: 圆形部分 + 文本 + 图标 + 间距 + 呼吸余量
        // 呼吸余量刻意放大,让中间按钮更长,以填掉两侧留白
        final tp = TextPainter(
          text: TextSpan(text: playLabel, style: labelStyle),
          maxLines: 1,
          textDirection: TextDirection.ltr,
        )..layout();
        return widget.roundBase + tp.width + _iconSize + theme.spacing.lg * 4;
    }
    return widget.roundBase;
  }

  List<double> _squishSizes(
    M3EThemeData theme,
    TextStyle labelStyle,
    String playLabel,
  ) {
    const n = 3;
    final natural = [
      for (var i = 0; i < n; i++)
        _naturalWidth(i, theme, labelStyle, playLabel),
    ];
    final sizes = List<double>.of(natural);

    final pressed = _pressed;
    final t = _curve.value;
    if (pressed == null || t <= 0) {
      return sizes;
    }

    final growth = natural[pressed] * widget.expandedRatio * t;
    sizes[pressed] += growth;

    // 邻居收缩: 中间 -> 各减 growth/2; 边缘 -> 唯一邻居减 growth
    if (pressed > 0 && pressed < n - 1) {
      sizes[pressed - 1] = math.max(0, sizes[pressed - 1] - growth / 2);
      sizes[pressed + 1] = math.max(0, sizes[pressed + 1] - growth / 2);
    } else if (pressed == 0 && n > 1) {
      sizes[1] = math.max(0, sizes[1] - growth);
    } else if (pressed == n - 1 && n > 1) {
      sizes[pressed - 1] = math.max(0, sizes[pressed - 1] - growth);
    }
    return sizes;
  }

  // ---- 交互 ----

  void _press(int i) {
    if (!_enabled(i)) {
      return;
    }
    M3EHaptics.trigger(widget.haptic);
    setState(() => _pressed = i);
    _controller.forward(from: 0);
  }

  void _release(int i) {
    if (_pressed != i) {
      return;
    }
    setState(() => _pressed = null);
    _controller.reverse();
    _fire(i);
  }

  void _cancel(int i) {
    if (_pressed != i) {
      return;
    }
    setState(() => _pressed = null);
    _controller.reverse();
  }

  // ---- 构建 ----

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    final labelStyle = theme.typeScale.bodyMedium;
    final playLabel = widget.isPlaying ? l10n.pause : l10n.play;
    final scheme = theme.colorScheme;

    // 其余控件用同款 FittedBox 防溢出: 空间不足时整行缩放而非横向溢出
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final sizes = _squishSizes(theme, labelStyle, playLabel);
          // 居中、三键紧密相邻; 通过加长中间按钮来缩小两侧留白
          return Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _button(
                  0,
                  sizes[0],
                  icon: M3EIcons.skip_previous,
                  label: null,
                  tooltip: l10n.previousTrack,
                  scheme: scheme,
                ),
                SizedBox(width: theme.spacing.sm),
                _button(
                  1,
                  sizes[1],
                  icon: widget.isPlaying ? M3EIcons.pause : M3EIcons.play_arrow,
                  label: playLabel,
                  tooltip: playLabel,
                  scheme: scheme,
                ),
                SizedBox(width: theme.spacing.sm),
                _button(
                  2,
                  sizes[2],
                  icon: M3EIcons.skip_next,
                  label: null,
                  tooltip: l10n.nextTrack,
                  scheme: scheme,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _button(
    int index,
    double width, {
    required IconData icon,
    required String? label,
    required String tooltip,
    required M3EColorScheme scheme,
  }) {
    final enabled = _enabled(index);
    final bool darkSurface =
        widget.useDarkSurface && scheme.brightness == Brightness.dark;
    final Color enabledBackground = label == null
        ? (darkSurface ? scheme.surfaceContainerHigh : scheme.primary)
        : (darkSurface ? scheme.surfaceContainerHighest : scheme.tertiary);
    final Color enabledForeground = label == null
        ? (darkSurface ? scheme.onSurface : scheme.onPrimary)
        : (darkSurface ? scheme.onSurface : scheme.onTertiary);
    // GestureDetector 持有手势(驱动 squish 动画),按钮只做视觉;
    // IgnorePointer 阻止按钮抢夺手势,behavior opaque 保证外层仍被命中。
    final Widget visual = label == null
        // 两侧纯图标: M3EIconButton 原生居中图标;
        // matchParentConstraints 让其随 squish 槽位宽度伸缩、保持圆角不裁切
        ? M3EIconButton(
            icon: Icon(icon),
            variant: M3EIconButtonVariant.tonal,
            size: M3EIconButtonSize.lg,
            shape: M3EIconButtonShapeVariant.round,
            matchParentConstraints: true,
            tooltip: tooltip,
            // 外层的 GestureDetector 负责点击；这里必须让按钮保持 enabled，
            // 否则 M3E 会使用 disabled 色而不是 tonal 色。
            onPressed: enabled ? () {} : null,
            decoration: M3EIconButtonDecoration(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return scheme.onSurface.withValues(alpha: 0.12);
                }
                return enabledBackground;
              }),
              foregroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return scheme.onSurface.withValues(alpha: 0.38);
                }
                return enabledForeground;
              }),
            ),
          )
        // 中间播放/暂停: 带 label 的 M3EButton, 用 fixedSize 精确等于 squish
        // 宽度并居中 icon+label, 不再依赖外层 SizedBox 强改宽度
        : M3EButton(
            icon: Icon(icon),
            label: Text(label),
            decoration: M3EButtonDecoration(
              fixedSize: Size(width, widget.buttonHeight),
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return scheme.onSurface.withValues(alpha: 0.12);
                }
                return enabledBackground;
              }),
              foregroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return scheme.onSurface.withValues(alpha: 0.38);
                }
                return enabledForeground;
              }),
            ),
            onPressed: enabled ? () {} : null,
            enabled: enabled,
            style: M3EButtonStyle.filled,
            size: M3EButtonSize.lg,
            shape: M3EButtonShape.round,
            tooltip: tooltip,
          );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _press(index) : null,
      onTapUp: enabled ? (_) => _release(index) : null,
      onTapCancel: () {
        if (enabled) {
          _cancel(index);
        }
      },
      child: IgnorePointer(
        child: SizedBox(
          width: width,
          height: widget.buttonHeight,
          child: visual,
        ),
      ),
    );
  }
}
