import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/features/settings/appearance_color_settings.dart';
import 'package:laetibeat/skins/expressive/design/theme/color_palette_settings.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../shared/layout/app_bottom_inset.dart';
import '../../../../../features/player/cover_provider.dart';

final detailCoverColorProvider = FutureProvider.family<Color, Uint8List>(
  (ref, bytes) => dominantCoverColor(bytes),
);

class DetailAction {
  const DetailAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tooltip,
    this.enabled = true,
    this.width,
  });

  final IconData icon;
  final String semanticLabel;
  final String? tooltip;
  final VoidCallback onPressed;
  final bool enabled;
  final double? width;
}

enum LibraryDetailLayout { stacked, row }

/// 专辑、歌单、艺人详情共用的网易云风格详情外壳。
class LibraryDetailScaffold extends ConsumerWidget {
  const LibraryDetailScaffold({
    super.key,
    required this.title,
    required this.coverBytes,
    required this.header,
    required this.sections,
    this.onMenu,
    this.onRefresh,
  });

  final String title;
  final Uint8List? coverBytes;
  final Widget header;
  final List<Widget> sections;
  final VoidCallback? onMenu;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baseTheme = M3ETheme.of(context);
    final scheme = _detailColorScheme(ref, baseTheme, coverBytes);
    final pageBackground = Color.alphaBlend(
      scheme.secondaryContainer.withValues(alpha: 0.20),
      scheme.surfaceContainerLow,
    );
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final scrollView = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverToBoxAdapter(child: header),
        for (final section in sections) SliverToBoxAdapter(child: section),
        SliverToBoxAdapter(
          child: SizedBox(height: AppSpacing.xxl + bottomInset),
        ),
      ],
    );

    return M3ETheme(
      data: AppTheme.withDetailTextEmphasis(baseTheme.withColorScheme(scheme)),
      child: Scaffold(
        backgroundColor: pageBackground,
        appBar: AppPageBar.detail(
          title: title,
          onMenu: onMenu,
          backgroundColor: pageBackground,
        ),
        body: onRefresh == null
            ? scrollView
            : m3e_core.M3EPullToRefreshIndicator(
                onRefresh: onRefresh!,
                onError: (Object error, StackTrace stack) {
                  M3ESnackbar.show(context, message: '刷新失败：$error');
                },
                style: m3e_core.M3EPullToRefreshStyle(
                  containerColor: scheme.surfaceContainerHigh,
                  indicatorColor: scheme.primary,
                ),
                child: scrollView,
              ),
      ),
    );
  }
}

M3EColorScheme _detailColorScheme(
  WidgetRef ref,
  M3EThemeData baseTheme,
  Uint8List? bytes,
) {
  if (bytes == null || bytes.isEmpty) return baseTheme.colorScheme;
  final seed = ref.watch(detailCoverColorProvider(bytes)).value;
  if (seed == null) return baseTheme.colorScheme;
  final paletteStyle = ref.watch(colorPaletteStyleProvider);
  final intensity = ref.watch(appThemeIntensityProvider);
  final amoled = ref.watch(amoledThemeProvider);
  final themed = MaterialYouColorScheme.fromSeed(
    seed,
    brightness: baseTheme.colorScheme.brightness,
    variant:
        paletteStyle.variant ??
        MaterialYouColorScheme.artworkVariantForSeed(seed),
    contrastLevel: intensity.contrastLevel,
    chromaMultiplier: intensity.chromaMultiplier,
  );
  final expressive = MaterialYouColorScheme.expressiveSurfaces(themed);
  return amoled
      ? MaterialYouColorScheme.amoledSurfaces(expressive)
      : expressive;
}

/// 网易云风格详情头部：左侧大封面、左对齐标题、信息行和操作区。
class LibraryDetailHeader extends StatelessWidget {
  const LibraryDetailHeader({
    super.key,
    required this.coverBytes,
    required this.title,
    this.actions = const <DetailAction>[],
    this.actionBar,
    this.coverUrl,
    this.subtitle,
    this.meta,
    this.layout = LibraryDetailLayout.stacked,
    this.belowActions,
    this.creatorName,
    this.creatorAvatar,
    this.infoTitle,
    this.infoText,
    this.onInfoTap,
  });

  final Uint8List? coverBytes;
  final String? coverUrl;
  final String title;
  final String? subtitle;
  final String? meta;
  final List<DetailAction> actions;
  final Widget? actionBar;
  final LibraryDetailLayout layout;
  final Widget? belowActions;
  final String? creatorName;
  final Widget? creatorAvatar;
  final String? infoTitle;
  final String? infoText;
  final VoidCallback? onInfoTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final isStacked = layout == LibraryDetailLayout.stacked;
    final coverSize = MediaQuery.sizeOf(context).width < 380
        ? 164.0
        : (isStacked ? 188.0 : 156.0);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: theme.typeScale.headlineLarge.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (creatorName != null && creatorName!.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _DetailCreatorRow(name: creatorName!, avatar: creatorAvatar),
        ],
        if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (meta != null && meta!.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            meta!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (infoText != null && infoText!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _DetailInfoBox(title: infoTitle, text: infoText!, onTap: onInfoTap),
        ],
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.centerLeft,
          child:
              actionBar ??
              m3e_core.M3EToggleButtonGroup(
                actions: <m3e_core.M3EToggleButtonGroupAction>[
                  for (final action in actions)
                    m3e_core.M3EToggleButtonGroupAction(
                      icon: Icon(action.icon),
                      semanticLabel: action.semanticLabel,
                      tooltip: action.tooltip ?? action.semanticLabel,
                      enabled: action.enabled,
                      width: action.width,
                      decoration: m3e_core.M3EToggleButtonDecoration(
                        borderRadius: action.width == null ? 18 : 999,
                      ),
                    ),
                ],
                type: m3e_core.M3EButtonGroupType.standard,
                shape: m3e_core.M3EButtonShape.round,
                size: m3e_core.M3EButtonSize.md,
                style: m3e_core.M3EButtonStyle.tonal,
                neighborSquish: true,
                selectedIndices: const <int>{},
                onSelectedIndicesChanged: (Set<int> indices) {
                  if (indices.isEmpty) return;
                  final action = actions[indices.first];
                  if (action.enabled) action.onPressed();
                },
              ),
        ),
      ],
    );

    final cover = M3EShapeContainer.cookie12Sided(
      width: coverSize,
      height: coverSize,
      child: _DetailCover(bytes: coverBytes, url: coverUrl, size: coverSize),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.lg,
        AppLayout.pageGutter,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (isStacked) ...<Widget>[
            Align(alignment: Alignment.centerLeft, child: cover),
            const SizedBox(height: AppSpacing.lg),
            info,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                cover,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: info),
              ],
            ),
          if (belowActions != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            belowActions!,
          ],
        ],
      ),
    );
  }
}

class _DetailCover extends StatelessWidget {
  const _DetailCover({
    required this.bytes,
    required this.url,
    required this.size,
  });

  final Uint8List? bytes;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    final hasArt = bytes != null && bytes!.isNotEmpty;
    if (hasArt) {
      return Image.memory(
        bytes!,
        fit: BoxFit.cover,
        width: size,
        height: size,
        gaplessPlayback: true,
        cacheWidth: 900,
      );
    }
    if (url != null) {
      return Image.network(
        url!,
        fit: BoxFit.cover,
        width: size,
        height: size,
        cacheWidth: 900,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : _fallback(scheme),
        errorBuilder: (_, _, _) => _fallback(scheme),
      );
    }
    return _fallback(scheme);
  }

  Widget _fallback(M3EColorScheme scheme) {
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          M3EIcons.music_note,
          size: size * 0.36,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _DetailCreatorRow extends StatelessWidget {
  const _DetailCreatorRow({required this.name, this.avatar});

  final String name;
  final Widget? avatar;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        M3EShapeContainer.circle(
          width: 28,
          height: 28,
          color: scheme.secondaryContainer,
          child:
              avatar ??
              Icon(
                M3EIcons.person,
                size: 16,
                color: scheme.onSecondaryContainer,
              ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.titleSmall.copyWith(color: scheme.onSurface),
          ),
        ),
      ],
    );
  }
}

class _DetailInfoBox extends StatelessWidget {
  const _DetailInfoBox({required this.text, this.title, this.onTap});

  final String? title;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final heading = title?.trim() ?? '';
    return Material(
      color: scheme.secondaryContainer.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (heading.isNotEmpty) ...<Widget>[
                      Text(
                        heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.titleSmall.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                    ],
                    Text(
                      text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodySmall.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  M3EIcons.chevron_right,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LibraryDetailActions extends StatelessWidget {
  const LibraryDetailActions({
    super.key,
    required this.isFavorite,
    required this.onFavorite,
    required this.onPlayAll,
    this.onDownload,
    this.onStartSelection,
    this.favoriteLabel = '收藏',
    this.unfavoriteLabel = '取消收藏',
  });

  final bool isFavorite;
  final VoidCallback onFavorite;
  final VoidCallback onPlayAll;
  final VoidCallback? onDownload;
  final VoidCallback? onStartSelection;
  final String favoriteLabel;
  final String unfavoriteLabel;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final callbacks = <VoidCallback>[];
    final actions = <M3EButtonGroupAction>[];

    ButtonLayerBuilder cookieBackground(M3EShapeKind kind, Color color) {
      return (BuildContext context, Set<WidgetState> states, Widget? child) {
        return M3EShapeContainer(
          kind: kind,
          color: color,
          child: child ?? const SizedBox.expand(),
        );
      };
    }

    callbacks.add(onFavorite);
    actions.add(
      M3EButtonGroupAction(
        icon: Icon(
          isFavorite ? M3EIcons.favorite : M3EIcons.favorite_border,
          size: 20,
        ),
        tooltip: isFavorite ? unfavoriteLabel : favoriteLabel,
        semanticLabel: isFavorite ? unfavoriteLabel : favoriteLabel,
        decoration: M3EButtonDecoration(
          borderRadius: 0,
          hoveredRadius: 0,
          pressedRadius: 0,
          backgroundColor: const WidgetStatePropertyAll<Color?>(
            Colors.transparent,
          ),
          foregroundColor: WidgetStatePropertyAll<Color?>(
            scheme.onSecondaryContainer,
          ),
          elevation: const WidgetStatePropertyAll<double?>(0),
          shadowColor: const WidgetStatePropertyAll<Color?>(Colors.transparent),
          backgroundBuilder: cookieBackground(
            M3EShapeKind.cookie4Sided,
            scheme.secondaryContainer,
          ),
        ),
      ),
    );
    callbacks.add(onPlayAll);
    actions.add(
      const M3EButtonGroupAction(
        icon: Icon(M3EIcons.play_arrow, size: 20),
        label: Text('播放全部'),
        decoration: M3EButtonDecoration(
          borderRadius: 28,
          hoveredRadius: 28,
          pressedRadius: 28,
          elevation: WidgetStatePropertyAll<double?>(0),
          shadowColor: WidgetStatePropertyAll<Color?>(Colors.transparent),
        ),
      ),
    );
    if (onDownload != null) {
      callbacks.add(onDownload!);
      actions.add(
        M3EButtonGroupAction(
          icon: const Icon(M3EIcons.download, size: 20),
          tooltip: '下载',
          semanticLabel: '下载',
          decoration: M3EButtonDecoration(
            borderRadius: 0,
            hoveredRadius: 0,
            pressedRadius: 0,
            backgroundColor: const WidgetStatePropertyAll<Color?>(
              Colors.transparent,
            ),
            foregroundColor: WidgetStatePropertyAll<Color?>(
              scheme.onSecondaryContainer,
            ),
            elevation: const WidgetStatePropertyAll<double?>(0),
            shadowColor: const WidgetStatePropertyAll<Color?>(
              Colors.transparent,
            ),
            backgroundBuilder: cookieBackground(
              M3EShapeKind.cookie12Sided,
              scheme.secondaryContainer,
            ),
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: M3EButtonGroup(
            type: M3EButtonGroupType.standard,
            direction: Axis.horizontal,
            shape: M3EButtonShape.square,
            size: M3EButtonSize.md,
            style: M3EButtonStyle.filled,
            neighborSquish: true,
            expandedRatio: 0.15,
            overflow: M3EButtonGroupOverflow.scroll,
            decoration: const M3EButtonDecoration(
              elevation: WidgetStatePropertyAll<double?>(0),
              shadowColor: WidgetStatePropertyAll<Color?>(Colors.transparent),
            ),
            actions: actions,
            onSelectedIndexChanged: (int? index) {
              if (index == null || index < 0 || index >= callbacks.length) {
                return;
              }
              callbacks[index]();
            },
          ),
        ),
        if (onStartSelection != null) ...<Widget>[
          const SizedBox(width: AppSpacing.sm),
          M3EButton(
            onPressed: onStartSelection,
            style: M3EButtonStyle.tonal,
            shape: M3EButtonShape.round,
            size: M3EButtonSize.md,
            tooltip: '全选',
            semanticLabel: '全选',
            decoration: const M3EButtonDecoration(
              minimumSize: Size(64, 56),
              fixedSize: Size(64, 56),
              padding: EdgeInsets.zero,
            ),
            child: const Icon(M3EIcons.checklist, size: 20),
          ),
        ],
      ],
    );
  }
}
