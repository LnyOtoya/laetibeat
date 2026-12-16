import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/online/online_provider.dart';
import '../../../../../features/online/online_image.dart';

class OnlineSheetPreviewPage extends ConsumerWidget {
  const OnlineSheetPreviewPage({
    super.key,
    required this.sheetId,
    required this.title,
  });

  final String sheetId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final pages = ref.watch(onlineSheetPreviewProvider(sheetId));
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: title.isEmpty ? '乐谱' : title),
      body: pages.when(
        loading: () => const Center(
          child: m3e_core.M3EContainedLoadingIndicator(width: 56, height: 56),
        ),
        error: (Object error, StackTrace stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('乐谱加载失败'),
                const SizedBox(height: AppSpacing.sm),
                Text('$error', textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                M3EButton(
                  style: M3EButtonStyle.tonal,
                  onPressed: () =>
                      ref.invalidate(onlineSheetPreviewProvider(sheetId)),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
        data: (List<OnlineSheetPage> items) {
          if (items.isEmpty) return const Center(child: Text('暂无乐谱内容'));
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.md,
              AppLayout.pageGutter,
              AppSpacing.xxl,
            ),
            itemCount: items.length,
            itemBuilder: (BuildContext context, int index) {
              final item = items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      '第 ${item.page} 页',
                      style: theme.typeScale.labelLarge.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(
                        aspectRatio: 0.74,
                        child: _SheetImage(url: item.url, scheme: scheme),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _SheetImage extends ConsumerWidget {
  const _SheetImage({required this.url, required this.scheme});

  final String url;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final imageConfig = ref.watch(onlineImageConfigProvider);
    final proxyUrl = imageConfig.proxyUrl(url);
    if (proxyUrl == null) {
      return ColoredBox(
        color: scheme.surfaceContainerHigh,
        child: Icon(
          M3EIcons.description,
          size: 48,
          color: scheme.onSurfaceVariant,
        ),
      );
    }
    return InteractiveViewer(
      maxScale: 4,
      child: Image.network(
        proxyUrl,
        headers: imageConfig.headers,
        fit: BoxFit.contain,
        loadingBuilder:
            (BuildContext context, Widget child, ImageChunkEvent? progress) {
              if (progress == null) return child;
              return const Center(
                child: M3ELoadingIndicator(
                  variant: M3ELoadingIndicatorVariant.contained,
                ),
              );
            },
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return ColoredBox(
            color: scheme.surfaceContainerHigh,
            child: Center(
              child: Icon(
                M3EIcons.broken_image,
                color: scheme.onSurfaceVariant,
              ),
            ),
          );
        },
      ),
    );
  }
}
