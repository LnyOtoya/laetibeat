import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../online/online_widgets.dart';

/// A single playlist/album entry used by the shared collection browser.
class CollectionEntry {
  const CollectionEntry({
    required this.title,
    required this.subtitle,
    this.coverUrl,
    this.cover,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String? coverUrl;

  /// 本地封面组件；为空时按 [coverUrl] 加载网络封面。
  final Widget? cover;
  final VoidCallback onTap;
}

/// Shared M3 Expressive grid for created/collected playlists and albums.
class CollectionGrid extends StatelessWidget {
  const CollectionGrid({super.key, required this.entries});

  final List<CollectionEntry> entries;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.73,
      ),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) {
        return _CollectionCard(entry: entries[index]);
      },
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({required this.entry});

  final CollectionEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final containerColor = Color.alphaBlend(
      scheme.secondaryContainer.withValues(alpha: 0.55),
      scheme.surface,
    );
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: containerColor,
      expanded: true,
      borderRadius: BorderRadius.circular(AppRadii.xl),
      padding: EdgeInsets.zero,
      onPressed: entry.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return entry.cover ??
                    OnlineCover(
                      url: entry.coverUrl,
                      size: constraints.maxWidth,
                      borderRadius: BorderRadius.zero,
                    );
              },
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.titleSmall.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared segmented-list presentation for the same collection entries.
class CollectionList extends StatelessWidget {
  const CollectionList({super.key, required this.entries});

  final List<CollectionEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final containerColor = Color.alphaBlend(
      scheme.secondaryContainer.withValues(alpha: 0.55),
      scheme.surface,
    );
    return m3e_core.M3ESegmentedList.builder(
      listPadding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      onTap: (int index) => entries[index].onTap(),
      decoration: m3e_core.M3ESegmentedListDecoration(
        color: containerColor,
        splashColor: scheme.onSurface.withValues(alpha: 0.12),
        highlightColor: scheme.onSurface.withValues(alpha: 0.08),
        hoverColor: scheme.onSurface.withValues(alpha: 0.08),
        outerRadius: 24,
        innerRadius: 12,
        pressedRadius: 8,
        pressedScale: 0.98,
        hoveredRadius: 16,
        gap: 2,
        padding: const EdgeInsets.all(4),
        margin: EdgeInsets.zero,
      ),
      itemBuilder: (BuildContext context, int index) {
        final entry = entries[index];
        return m3e_core.M3EListItem(
          minHeight: 64,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: SizedBox.square(
            dimension: 52,
            child: entry.cover ?? OnlineCover(url: entry.coverUrl, size: 52),
          ),
          headline: Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.bodyLarge.copyWith(color: scheme.onSurface),
          ),
          supportingText: Text(
            entry.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.bodySmall.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          trailing: Icon(
            M3EIcons.chevron_right,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
        );
      },
    );
  }
}

/// Skeleton grid shown before the first collection page is loaded.
class CollectionSkeleton extends StatelessWidget {
  const CollectionSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.md,
        AppLayout.pageGutter,
        AppSpacing.xl,
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.73,
      ),
      itemCount: 6,
      itemBuilder: (BuildContext context, int index) {
        return M3ECard(
          variant: M3ECardVariant.filled,
          color: scheme.surfaceContainerHigh,
          expanded: true,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1,
                child: ColoredBox(color: scheme.surfaceContainerHighest),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SkeletonBar(width: 112, color: scheme.surfaceContainer),
                    const SizedBox(height: AppSpacing.sm),
                    _SkeletonBar(width: 72, color: scheme.surfaceContainer),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.width, required this.color});

  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

/// Shared empty state for a collection page.
class CollectionEmpty extends StatelessWidget {
  const CollectionEmpty({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(title: title, message: message, icon: icon);
  }
}

/// Shared error state for a collection page.
class CollectionError extends StatelessWidget {
  const CollectionError({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      title: '加载失败',
      message: '$error',
      icon: M3EIcons.error,
      action: M3EButton(
        style: M3EButtonStyle.tonal,
        onPressed: onRetry,
        child: const Text('重试'),
      ),
    );
  }
}
