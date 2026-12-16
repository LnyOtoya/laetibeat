import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/online/online_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import 'online_user_page.dart';
import 'online_widgets.dart';

class OnlineFansPage extends ConsumerStatefulWidget {
  const OnlineFansPage({super.key, required this.uid, this.total});

  final String uid;
  final int? total;

  @override
  ConsumerState<OnlineFansPage> createState() => _OnlineFansPageState();
}

class _OnlineFansPageState extends ConsumerState<OnlineFansPage> {
  static const int _pageSize = 30;

  final List<OnlineFollowUser> _users = <OnlineFollowUser>[];
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  bool _initialized = false;
  bool _searching = false;
  String _searchQuery = '';
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 400) _loadMore();
  }

  Future<void> _loadMore({bool reset = false}) async {
    if (reset) {
      setState(() {
        _users.clear();
        _page = 1;
        _loading = false;
        _hasMore = true;
        _initialized = false;
        _error = null;
      });
    }
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(
        onlineUserFollowersPageProvider((
          uid: widget.uid,
          page: _page,
          limit: _pageSize,
        )).future,
      );
      if (!mounted) return;
      setState(() {
        _users.addAll(page.users);
        _page += 1;
        _hasMore = page.hasMore;
        _loading = false;
        _initialized = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _initialized = true;
        _error = error;
      });
    }
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchQuery = '';
        _searchController.clear();
      }
    });
    if (_searching) unawaited(_loadAllForSearch());
  }

  Future<void> _loadAllForSearch() async {
    while (mounted && _hasMore && _page <= 20) {
      if (_loading) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final before = _users.length;
      await _loadMore();
      if (_error != null || _users.length == before) break;
    }
  }

  List<OnlineFollowUser> get _visibleUsers {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _users;
    return _users
        .where(
          (user) =>
              user.nickname.toLowerCase().contains(query) ||
              user.signature.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  void _openUser(OnlineFollowUser user) {
    pushMobileRootPage(
      context,
      OnlineUserDetailPage(
        uid: user.id,
        fallbackName: user.nickname,
        fallbackAvatar: user.avatarUrl,
      ),
      name: MobileRoutes.libraryArtists,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: '粉丝',
        onSearch: _toggleSearch,
        showLayout: false,
      ),
      body: Column(
        children: <Widget>[
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: OnlineLocalSearchBar(
                controller: _searchController,
                hintText: '搜索粉丝',
                onChanged: (value) => setState(() => _searchQuery = value),
                onClose: _toggleSearch,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${widget.total ?? _users.length} 粉丝',
                  style: theme.typeScale.bodyMedium.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          Expanded(child: _buildBody(theme, scheme, bottomInset)),
        ],
      ),
    );
  }

  Widget _buildBody(
    M3EThemeData theme,
    M3EColorScheme scheme,
    double bottomInset,
  ) {
    if (!_initialized && _loading) {
      return const Center(
        child: m3e_core.M3EContainedLoadingIndicator(
          width: 56,
          height: 56,
          shapes: <m3e_core.Shapes>[
            m3e_core.Shapes.softBurst,
            m3e_core.Shapes.pill,
            m3e_core.Shapes.c4SidedCookie,
          ],
        ),
      );
    }
    if (!_initialized && _error != null) {
      return AppEmptyState(
        title: '粉丝加载失败',
        message: '$_error',
        icon: M3EIcons.error,
        action: M3EButton(
          style: M3EButtonStyle.tonal,
          onPressed: _loadMore,
          child: const Text('重试'),
        ),
      );
    }
    final visible = _visibleUsers;
    if (visible.isEmpty) {
      if (_searching && _searchQuery.trim().isNotEmpty && _users.isNotEmpty) {
        return const AppEmptyState(
          title: '没有匹配结果',
          message: '换个关键词试试',
          icon: M3EIcons.search,
        );
      }
      return const AppEmptyState(
        title: '还没有粉丝',
        message: '有用户关注你后会显示在这里',
        icon: M3EIcons.favorite,
      );
    }
    final showFooter = !_searching && (_hasMore || _error != null);
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: () => _loadMore(reset: true),
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: m3e_core.M3ESegmentedList.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: visible.length + (showFooter ? 1 : 0),
        listPadding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
        onTap: (int index) {
          if (index < visible.length) _openUser(visible[index]);
        },
        decoration: m3e_core.M3ESegmentedListDecoration(
          color: Color.alphaBlend(
            scheme.secondaryContainer.withValues(alpha: 0.55),
            scheme.surface,
          ),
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
          if (index >= visible.length) {
            return m3e_core.M3EListItem(
              minHeight: 64,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              headline: Center(
                child: _error != null
                    ? TextButton(
                        onPressed: _loadMore,
                        child: const Text('加载更多失败，点击重试'),
                      )
                    : const m3e_core.M3EContainedLoadingIndicator(
                        width: 28,
                        height: 28,
                        shapes: <m3e_core.Shapes>[
                          m3e_core.Shapes.pill,
                          m3e_core.Shapes.c4SidedCookie,
                        ],
                      ),
              ),
            );
          }
          final user = visible[index];
          final supporting = user.signature.trim().isNotEmpty
              ? user.signature.trim()
              : '${user.follows} 关注 · ${user.followeds} 粉丝';
          return m3e_core.M3EListItem(
            minHeight: 64,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: _roundAvatar(user.avatarUrl),
            headline: Text(
              user.nickname,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.typeScale.bodyLarge.copyWith(
                color: scheme.onSurface,
              ),
            ),
            supportingText: Text(
              supporting,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _roundAvatar(String? url) {
    return M3EShapeContainer.circle(
      width: 52,
      height: 52,
      child: OnlineCover(url: url, size: 52, borderRadius: BorderRadius.zero),
    );
  }
}
