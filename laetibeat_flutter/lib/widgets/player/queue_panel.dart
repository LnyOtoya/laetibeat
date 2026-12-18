import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/components/lists/components/m3e_list_item_scope.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../skins/expressive/design/design.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../features/settings/appearance_color_settings.dart';
import '../../skins/expressive/design/theme/color_palette_settings.dart';
import '../../features/player/cover_provider.dart';
import '../../features/player/player_provider.dart';

/// 播放队列面板。
///
/// 同时用于桌面/侧栏的队列浮层和移动端播放器的队列 detent。视觉保持
/// 现有 M3E 列表风格，滑动与拖动由 [m3e_core.M3EReorderableDismissibleList]
/// 提供。
class QueuePanel extends ConsumerWidget {
  const QueuePanel({
    super.key,
    this.onClose,
    this.showGrabber = false,
    this.onVerticalDragStart,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
  });

  final VoidCallback? onClose;
  final bool showGrabber;
  final GestureDragStartCallback? onVerticalDragStart;
  final GestureDragUpdateCallback? onVerticalDragUpdate;
  final GestureDragEndCallback? onVerticalDragEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baseTheme = M3ETheme.of(context);
    final cover = ref.watch(playbackCoverProvider).value;
    final paletteStyle = ref.watch(colorPaletteStyleProvider);
    final intensity = ref.watch(appThemeIntensityProvider);
    final scheme = cover == null
        ? baseTheme.colorScheme
        : MaterialYouColorScheme.fromSeed(
            cover.coverColor,
            brightness: baseTheme.colorScheme.brightness,
            variant:
                paletteStyle.variant ??
                MaterialYouColorScheme.artworkVariantForSeed(cover.coverColor),
            contrastLevel: intensity.contrastLevel,
            chromaMultiplier: intensity.chromaMultiplier,
          );
    final theme = baseTheme.withColorScheme(scheme);
    final l10n = AppLocalizations.of(context);
    final player = ref.watch(playerProvider);
    final notifier = ref.read(playerProvider.notifier);

    return M3ETheme(
      data: theme,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(showGrabber ? AppRadii.xl : AppRadii.md),
            bottom: Radius.circular(showGrabber ? 0 : AppRadii.md),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            theme.spacing.lg,
            showGrabber ? theme.spacing.xs : theme.spacing.md,
            theme.spacing.md,
            theme.spacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (showGrabber)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: onVerticalDragStart,
                  onVerticalDragUpdate: onVerticalDragUpdate,
                  onVerticalDragEnd: onVerticalDragEnd,
                  child: _QueueGrabber(color: scheme.onSurfaceVariant),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: showGrabber ? onVerticalDragStart : null,
                onVerticalDragUpdate: showGrabber ? onVerticalDragUpdate : null,
                onVerticalDragEnd: showGrabber ? onVerticalDragEnd : null,
                child: Padding(
                  padding: EdgeInsets.only(top: theme.spacing.md),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.queueTitle,
                      key: const ValueKey<String>('queue_title'),
                      style: theme.typeScale.headlineMedium,
                    ),
                  ),
                ),
              ),
              SizedBox(height: theme.spacing.sm),
              Expanded(
                child: player.shuffle
                    ? Center(
                        child: Text(
                          l10n.shufflePlaying,
                          style: theme.typeScale.titleMedium.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : player.queue.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.queue_music,
                              size: 40,
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.4,
                              ),
                            ),
                            SizedBox(height: theme.spacing.sm),
                            Text(
                              l10n.queueEmpty,
                              style: theme.typeScale.titleMedium,
                            ),
                            SizedBox(height: theme.spacing.xs),
                            Text(
                              l10n.queueEmptySubtitle,
                              style: theme.typeScale.bodyMedium.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : m3e_core.M3EReorderableDismissibleList(
                        itemCount: player.queue.length,
                        keyBuilder: (int index) =>
                            ObjectKey(player.queue[index]),
                        onTap: (int index) {
                          notifier.play(index);
                          onClose?.call();
                        },
                        onReorder: notifier.reorderQueue,
                        onDismiss:
                            (int index, DismissDirection direction) async {
                              if (direction == DismissDirection.startToEnd) {
                                notifier.moveToNextInQueue(index);
                                // 右滑“下一首播放”后卡片弹回，不删除队列项。
                                return false;
                              }
                              notifier.removeFromQueue(index);
                              return true;
                            },
                        style: m3e_core.M3EDismissibleCardStyle(
                          direction: DismissDirection.horizontal,
                          color: scheme.surfaceContainerHigh,
                          gap: 2,
                          outerRadius: 14,
                          innerRadius: 4,
                          elevation: 0,
                          padding: EdgeInsets.zero,
                          margin: EdgeInsets.zero,
                          actions: <m3e_core.M3ESwipeAction>[
                            m3e_core.M3ESwipeAction(
                              icon: const Icon(Icons.queue_play_next),
                              label: Text(l10n.playNext),
                              isPrimary: true,
                              dismissOnTap: true,
                            ),
                          ],
                          secondaryActions: <m3e_core.M3ESwipeAction>[
                            m3e_core.M3ESwipeAction(
                              icon: const Icon(Icons.delete_outline),
                              label: Text(l10n.actionDelete),
                              isPrimary: true,
                              dismissOnTap: true,
                              backgroundColor: scheme.errorContainer,
                              foregroundColor: scheme.onErrorContainer,
                            ),
                          ],
                        ),
                        itemBuilder: (BuildContext context, int index) {
                          final track = player.queue[index];
                          final selected = index == player.currentIndex;
                          return M3EListItemScope(
                            child: M3EListItem(
                              selected: selected,
                              leading: Icon(
                                selected
                                    ? (player.isPlaying
                                          ? Icons.graphic_eq
                                          : Icons.pause_circle_outline)
                                    : Icons.music_note,
                                size: 20,
                                color: selected
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                              headline: track.title,
                              supportingText: track.artist,
                              trailingText: track.duration,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueueGrabber extends StatelessWidget {
  const _QueueGrabber({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpacing.md,
      child: Center(
        child: Container(
          width: AppSpacing.xxl,
          height: AppSpacing.xs,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.38),
            borderRadius: AppRadii.fullAll,
          ),
        ),
      ),
    );
  }
}
