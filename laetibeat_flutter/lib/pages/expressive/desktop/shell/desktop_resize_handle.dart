import 'package:material_ui/material_ui.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

/// 桌面三栏 Shell 的拖拽分隔条。
class DesktopResizeHandle extends StatefulWidget {
  const DesktopResizeHandle({
    super.key,
    required this.onDrag,
    required this.onDoubleTap,
    this.onDragEnd,
    this.semanticLabel,
  });

  final ValueChanged<double> onDrag;
  final VoidCallback onDoubleTap;
  final VoidCallback? onDragEnd;
  final String? semanticLabel;

  @override
  State<DesktopResizeHandle> createState() => _DesktopResizeHandleState();
}

class _DesktopResizeHandleState extends State<DesktopResizeHandle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        label: widget.semanticLabel ?? '调整区域宽度',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
          onHorizontalDragEnd: (_) => widget.onDragEnd?.call(),
          onDoubleTap: widget.onDoubleTap,
          child: SizedBox(
            width: 8,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: _hovered ? 2 : 1,
                color: _hovered
                    ? scheme.primary.withValues(alpha: 0.72)
                    : scheme.outlineVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
