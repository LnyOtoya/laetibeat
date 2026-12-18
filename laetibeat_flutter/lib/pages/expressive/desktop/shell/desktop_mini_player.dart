import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../features/player/player_provider.dart';
import '../../../../widgets/player/mini_player_shelf.dart';

/// 桌面底部 MiniPlayer：播放器 Dock 隐藏时接管播放控制。
class DesktopMiniPlayer extends ConsumerWidget {
  const DesktopMiniPlayer({super.key, required this.onExpand});

  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasTrack = ref.watch(
      playerProvider.select((state) => state.current != null),
    );
    if (!hasTrack) return const SizedBox.shrink();

    final scheme = M3ETheme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: MiniPlayerShelf(
          standalone: true,
          showGrabber: false,
          onTap: onExpand,
        ),
      ),
    );
  }
}
