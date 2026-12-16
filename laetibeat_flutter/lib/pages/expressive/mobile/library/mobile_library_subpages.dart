import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../skins/expressive/design/design.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../mobile_navigation.dart';
import '../../../../features/library/library_refresh.dart';
import '../../../../features/library/library_source_filter.dart';
import 'views/albums_library_view.dart';
import 'views/artists_library_view.dart';
import 'views/playlists_library_view.dart';
import 'views/songs_library_view.dart';
import 'widgets/song_sort_sheet.dart';

/// 子页面排序动作。
///
/// 需要 `ref` 才能读写排序设置，因此由页面壳统一注入，视图本身不再持有
/// 排序入口。
typedef _SubpageSortHandler =
    Future<void> Function(BuildContext context, WidgetRef ref);

/// 媒体库子页面共用 Scaffold。
///
/// 顶部栏由 [AppPageBar.subpage] 统一提供；布局状态（网格/列表）上提到这里，
/// 这样顶部栏的布局按钮和页面内容读的是同一份状态。
class _MobileLibrarySubpage extends ConsumerStatefulWidget {
  const _MobileLibrarySubpage({
    required this.title,
    required this.childBuilder,
    this.showLayout = false,
    this.onSort,
    this.onRefresh,
  });

  final String title;
  final Widget Function(bool isGrid) childBuilder;

  /// 是否显示布局切换按钮。歌曲类页面不显示。
  final bool showLayout;

  /// 为空时排序按钮显示但禁用。
  final _SubpageSortHandler? onSort;
  final Future<void> Function()? onRefresh;

  @override
  ConsumerState<_MobileLibrarySubpage> createState() =>
      _MobileLibrarySubpageState();
}

class _MobileLibrarySubpageState extends ConsumerState<_MobileLibrarySubpage> {
  bool _isGrid = true;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final sortHandler = widget.onSort;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppPageBar.subpage(
        title: widget.title,
        onSearch: () => openMobileSearch(context),
        onSort: sortHandler == null ? null : () => sortHandler(context, ref),
        showLayout: widget.showLayout,
        isGrid: _isGrid,
        onToggleLayout: widget.showLayout
            ? () => setState(() => _isGrid = !_isGrid)
            : null,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final content = widget.childBuilder(_isGrid);
    if (widget.onRefresh == null) return content;
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: widget.onRefresh!,
      onError: (Object error, StackTrace stack) {
        M3ESnackbar.show(context, message: '刷新失败：$error');
      },
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: M3ETheme.of(context).colorScheme.surfaceContainerHigh,
        indicatorColor: M3ETheme.of(context).colorScheme.primary,
      ),
      child: content,
    );
  }
}

class MobileLibrarySongsPage extends ConsumerWidget {
  const MobileLibrarySongsPage({super.key, this.sourceFilter, this.title});

  /// 当入口需要固定来源时注入；为空则使用全局来源设置。
  final LibrarySourceFilter? sourceFilter;
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget content = sourceFilter == null
        ? const SongsLibraryView()
        : ProviderScope(
            overrides: [
              librarySourceFilterProvider.overrideWithValue(sourceFilter!),
            ],
            child: const SongsLibraryView(),
          );

    return _MobileLibrarySubpage(
      title: title ?? AppLocalizations.of(context).libraryAllSongs,
      onSort: showSongSortSheet,
      onRefresh: () => ref.read(libraryRefreshServiceProvider).refresh(),
      childBuilder: (_) => content,
    );
  }
}

/// 给子页面注入固定的来源筛选，避免依赖全局“歌曲来源”设置。
Widget _withSourceFilter(LibrarySourceFilter? filter, Widget child) {
  if (filter == null) return child;
  return ProviderScope(
    overrides: [librarySourceFilterProvider.overrideWithValue(filter)],
    child: child,
  );
}

class MobileLibraryAlbumsPage extends ConsumerWidget {
  const MobileLibraryAlbumsPage({super.key, this.sourceFilter});

  /// 为空时跟随全局歌曲来源设置。
  final LibrarySourceFilter? sourceFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _MobileLibrarySubpage(
      title: AppLocalizations.of(context).libraryAlbums,
      showLayout: true,
      onRefresh: () => ref.read(libraryRefreshServiceProvider).refresh(),
      childBuilder: (bool isGrid) =>
          _withSourceFilter(sourceFilter, AlbumsLibraryView(isGrid: isGrid)),
    );
  }
}

class MobileLibraryArtistsPage extends ConsumerWidget {
  const MobileLibraryArtistsPage({super.key, this.sourceFilter});

  /// 为空时跟随全局歌曲来源设置。
  final LibrarySourceFilter? sourceFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _MobileLibrarySubpage(
      title: AppLocalizations.of(context).libraryArtists,
      showLayout: true,
      onRefresh: () => ref.read(libraryRefreshServiceProvider).refresh(),
      childBuilder: (bool isGrid) =>
          _withSourceFilter(sourceFilter, ArtistsLibraryView(isGrid: isGrid)),
    );
  }
}

class MobileLibraryPlaylistsPage extends ConsumerWidget {
  const MobileLibraryPlaylistsPage({super.key, this.sourceFilter});

  /// 为空时跟随全局歌曲来源设置。
  final LibrarySourceFilter? sourceFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _MobileLibrarySubpage(
      title: AppLocalizations.of(context).libraryPlaylists,
      showLayout: true,
      onRefresh: () => ref.read(libraryRefreshServiceProvider).refresh(),
      childBuilder: (bool isGrid) =>
          _withSourceFilter(sourceFilter, PlaylistsLibraryView(isGrid: isGrid)),
    );
  }
}
