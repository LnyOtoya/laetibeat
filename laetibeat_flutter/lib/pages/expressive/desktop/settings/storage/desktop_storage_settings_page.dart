import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../../features/settings/cache_actions.dart';
import '../../../../../features/settings/cache_usage_service.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../widgets/settings/settings_pane.dart';

/// 桌面端缓存与储存设置。
class DesktopStorageSettingsPage extends ConsumerWidget {
  const DesktopStorageSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final usage = ref.watch(cacheUsageProvider);
    final limits = ref.watch(cacheLimitsProvider);

    return SettingsPane(
      title: l10n.settingsStorage,
      children: <Widget>[
        usage.when(
          loading: () => const Center(
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
            ),
          ),
          error: (Object error, StackTrace? stack) => Text(
            '${l10n.cacheScanFailed}：$error',
            style: theme.typeScale.bodyMedium.copyWith(color: scheme.error),
          ),
          data: (CacheUsageSnapshot snapshot) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                M3EListItem(
                  headline: l10n.cacheCurrent,
                  supportingText: formatCacheBytes(snapshot.totalBytes),
                  leading: const Icon(M3EIcons.storage),
                ),
                SizedBox(height: theme.spacing.sm),
                M3EListItem(
                  headline: l10n.cacheLocalLabel,
                  supportingText: formatCacheBytes(snapshot.local.totalBytes),
                  leading: const Icon(M3EIcons.folder_open),
                ),
                M3EListItem(
                  headline: l10n.cacheSubsonicLabel,
                  supportingText: formatCacheBytes(
                    snapshot.subsonic.totalBytes,
                  ),
                  leading: const Icon(M3EIcons.cloud),
                ),
                M3EListItem(
                  headline: l10n.cacheLxLabel,
                  supportingText: formatCacheBytes(snapshot.lx.totalBytes),
                  leading: const Icon(M3EIcons.extension),
                ),
                M3EListItem(
                  headline: l10n.cacheOnline,
                  supportingText:
                      '${formatCacheBytes(snapshot.onlineBytes)} · '
                      '${l10n.cacheOnlineLimit(kOnlineCacheLimitMb)}',
                  leading: const Icon(M3EIcons.cloud),
                ),
                SizedBox(height: theme.spacing.lg),
                M3EListItem(
                  headline: l10n.cacheLimit,
                  supportingText: limits.isUnlimited
                      ? l10n.cacheUnlimited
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
                      label: Text(l10n.cacheClean),
                      style: M3EButtonStyle.tonal,
                      onPressed: () => _clearCache(context, ref),
                    ),
                    M3EButton(
                      label: Text(l10n.clearOnlineCache),
                      style: M3EButtonStyle.text,
                      onPressed: () => _clearOnlineCache(context, ref),
                    ),
                    M3EButton(
                      label: Text(l10n.cacheRescan),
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
    final l10n = AppLocalizations.of(context);
    final labels = <String, int>{
      for (final mb in kCacheLimitMbLevels) formatCacheLimitLabel(mb): mb,
    };
    final current = ref.read(cacheLimitsProvider).totalMb;
    final currentLabel = formatCacheLimitLabel(current);
    final picked = await M3EDialog.showSelectionScreen(
      context,
      title: l10n.cacheLimit,
      options: labels.keys.toList(growable: false),
      initialSelection: <String>[currentLabel],
      icon: const Icon(M3EIcons.storage),
    );
    if (picked == null || picked.isEmpty) return;
    final mb = labels[picked.first];
    if (mb == null) return;
    await ref.read(cacheActionsProvider).setTotalMb(mb);
    ref.invalidate(cacheUsageProvider);
  }

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(cacheActionsProvider).clearAllCaches();
      ref.invalidate(cacheUsageProvider);
      if (context.mounted) {
        M3ESnackbar.show(context, message: l10n.cacheCleared);
      }
    } catch (error) {
      if (context.mounted) {
        M3ESnackbar.show(
          context,
          message: l10n.cacheClearFailed(error.toString()),
        );
      }
    }
  }

  Future<void> _clearOnlineCache(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(cacheActionsProvider).clearOnlineCaches();
      ref.invalidate(cacheUsageProvider);
      if (context.mounted) {
        M3ESnackbar.show(context, message: l10n.cacheCleared);
      }
    } catch (error) {
      if (context.mounted) {
        M3ESnackbar.show(
          context,
          message: l10n.cacheClearFailed(error.toString()),
        );
      }
    }
  }
}
