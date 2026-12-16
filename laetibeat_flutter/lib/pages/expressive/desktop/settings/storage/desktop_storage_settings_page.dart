import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../src/rust/api/library.dart' as rust_library;
import '../../../../../features/library/cover_cache.dart';
import '../../../../../features/player/cover_provider.dart';
import '../../../../../features/online/lx_search_provider.dart';
import '../../../../../features/settings/cache_usage_service.dart';
import '../../../../../features/library/music_library_provider.dart';
import '../../../../../features/settings/persistence.dart';
import '../../../../../widgets/settings/settings_pane.dart';
import '../../../../../features/library/subsonic_provider.dart';

/// 桌面端缓存与储存设置。
class DesktopStorageSettingsPage extends ConsumerWidget {
  const DesktopStorageSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final usage = ref.watch(cacheUsageProvider);
    final limits = ref.watch(cacheLimitsProvider);

    return SettingsPane(
      title: '储存',
      children: <Widget>[
        usage.when(
          loading: () => const Center(
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
            ),
          ),
          error: (Object error, StackTrace? stack) => Text(
            '缓存扫描失败：$error',
            style: theme.typeScale.bodyMedium.copyWith(color: scheme.error),
          ),
          data: (CacheUsageSnapshot snapshot) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                M3EListItem(
                  headline: '当前缓存',
                  supportingText: formatCacheBytes(snapshot.totalBytes),
                  leading: const Icon(M3EIcons.storage),
                ),
                SizedBox(height: theme.spacing.sm),
                M3EListItem(
                  headline: '本地缓存',
                  supportingText: formatCacheBytes(snapshot.local.totalBytes),
                  leading: const Icon(M3EIcons.folder_open),
                ),
                M3EListItem(
                  headline: 'Subsonic 缓存',
                  supportingText: formatCacheBytes(
                    snapshot.subsonic.totalBytes,
                  ),
                  leading: const Icon(M3EIcons.cloud),
                ),
                M3EListItem(
                  headline: 'LX 缓存',
                  supportingText: formatCacheBytes(snapshot.lx.totalBytes),
                  leading: const Icon(M3EIcons.extension),
                ),
                SizedBox(height: theme.spacing.lg),
                M3EListItem(
                  headline: '缓存上限',
                  supportingText: limits.isUnlimited
                      ? '不限制'
                      : formatCacheLimitLabel(limits.totalMb),
                  leading: const Icon(M3EIcons.tune),
                  onTap: () => _pickLimit(context, ref),
                ),
                SizedBox(height: theme.spacing.lg),
                Wrap(
                  spacing: theme.spacing.sm,
                  runSpacing: theme.spacing.sm,
                  children: <Widget>[
                    M3EButton(
                      label: const Text('清理缓存'),
                      style: M3EButtonStyle.tonal,
                      onPressed: () => _clearCache(context, ref),
                    ),
                    M3EButton(
                      label: const Text('重新扫描'),
                      style: M3EButtonStyle.text,
                      onPressed: () => ref.invalidate(cacheUsageProvider),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _pickLimit(BuildContext context, WidgetRef ref) async {
    final labels = <String, int>{
      for (final mb in kCacheLimitMbLevels) formatCacheLimitLabel(mb): mb,
    };
    final current = ref.read(cacheLimitsProvider).totalMb;
    final currentLabel = formatCacheLimitLabel(current);
    final picked = await M3EDialog.showSelectionScreen(
      context,
      title: '缓存上限',
      options: labels.keys.toList(growable: false),
      initialSelection: <String>[currentLabel],
      icon: const Icon(M3EIcons.storage),
    );
    if (picked == null || picked.isEmpty) return;
    final mb = labels[picked.first];
    if (mb == null) return;
    await ref.read(cacheLimitsProvider.notifier).setTotalMb(mb);
    await _applyLimits(ref);
    ref.invalidate(cacheUsageProvider);
  }

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    final servers =
        ref.read(subsonicServersProvider).value ??
        const <SubsonicServerConfig>[];
    try {
      await rust_library.clearLyricsCache();
      await remoteCoverDiskCache.clearAll();
      await lxCoverDiskCache.clearAll();
      await ref.read(librarySnapshotStoreProvider).clear();
      for (final server in servers) {
        await rust_library.clearRemoteLibrary(sourceId: server.id);
      }
      ref.invalidate(coverProvider);
      ref.invalidate(remoteCoverSourceProvider);
      ref.invalidate(lxCoverSourceProvider);
      ref.invalidate(lxSearchProvider);
      ref.invalidate(musicLibraryProvider);
      await _applyLimits(ref);
      ref.invalidate(cacheUsageProvider);
      if (context.mounted) {
        M3ESnackbar.show(context, message: '缓存已清理');
      }
    } catch (error) {
      if (context.mounted) {
        M3ESnackbar.show(context, message: '清理失败：$error');
      }
    }
  }

  Future<void> _applyLimits(WidgetRef ref) async {
    await applyCacheLimitsToCovers(
      limits: ref.read(cacheLimitsProvider),
      localCovers: ref.read(coverProvider),
      remoteCovers: ref.read(remoteCoverSourceProvider),
      lxCovers: ref.read(lxCoverSourceProvider),
    );
  }
}
