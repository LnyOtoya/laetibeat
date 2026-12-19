import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../app/app_mode.dart';
import '../../../../../features/online/online_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import 'online_artist_page.dart';
import 'online_user_page.dart';
import 'online_widgets.dart';

enum _FollowTab { all, artists, users }

class _FollowListState<T> {
  final List<T> items = <T>[];
  final ScrollController controller = ScrollController();
  int page = 1;
  bool loading = false;
  bool hasMore = true;
  bool initialized = false;
  Object? error;

  void reset() {
    items.clear();
    page = 1;
    loading = false;
    hasMore = true;
    initialized = false;
    error = null;
  }

  void dispose() {
    controller.dispose();
  }
}

class OnlineFollowsPage extends ConsumerStatefulWidget {
  const OnlineFollowsPage({super.key});

  @override
  ConsumerState<OnlineFollowsPage> createState() => _OnlineFollowsPageState();
}

class _OnlineFollowsPageState extends ConsumerState<OnlineFollowsPage> {
  static const int _pageSize = 30;

  _FollowTab _tab = _FollowTab.artists;
  final _FollowListState<OnlineArtist> _artists =
      _FollowListState<OnlineArtist>();
  final _FollowListState<OnlineFollowUser> _users =
      _FollowListState<OnlineFollowUser>();
  final ScrollController _allController = ScrollController();
  String? _uid;
  int? _artistTotal;
  int? _userTotal;
  bool _searching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _artists.controller.addListener(() {
      if (_tab == _FollowTab.artists) _loadArtists();
    });
    _users.controller.addListener(() {
      if (_tab == _FollowTab.users) _loadUsers();
    });
    _allController.addListener(_onAllScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadArtists();
      _loadUsers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _artists.dispose();
    _users.dispose();
    _allController.dispose();
    super.dispose();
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
    await Future.wait<void>(<Future<void>>[_loadAllArtists(), _loadAllUsers()]);
  }

  Future<void> _loadAllArtists() async {
    while (mounted && _artists.hasMore) {
      if (_artists.loading) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final before = _artists.items.length;
      await _loadArtists();
      if (_artists.error != null || _artists.items.length == before) break;
    }
  }

  Future<void> _loadAllUsers() async {
    while (mounted && _users.hasMore) {
      if (_users.loading) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final before = _users.items.length;
      await _loadUsers();
      if (_users.error != null || _users.items.length == before) break;
    }
  }

  List<OnlineArtist> get _visibleArtists {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _artists.items;
    return _artists.items
        .where(
          (artist) =>
              artist.name.toLowerCase().contains(query) ||
              artist.aliases.any(
                (alias) => alias.toLowerCase().contains(query),
              ),
        )
        .toList(growable: false);
  }

  List<OnlineFollowUser> get _visibleUsers {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _users.items;
    return _users.items
        .where(
          (user) =>
              user.nickname.toLowerCase().contains(query) ||
              user.signature.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  void _onAllScroll() {
    if (_tab != _FollowTab.all) return;
    if (_allController.position.extentAfter < 300) {
      _loadArtists();
      _loadUsers();
    }
  }

  Future<void> _loadArtists({bool reset = false}) async {
    final state = _artists;
    if (reset) setState(state.reset);
    if (state.loading || !state.hasMore) return;
    setState(() {
      state.loading = true;
      state.error = null;
    });
    try {
      final page = await ref.read(
        onlineFollowedArtistsPageProvider((
          page: state.page,
          limit: _pageSize,
        )).future,
      );
      if (!mounted) return;
      setState(() {
        state.items.addAll(page.artists);
        state.page += 1;
        state.hasMore = page.hasMore;
        state.loading = false;
        state.initialized = true;
        _artistTotal = page.total;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        state.loading = false;
        state.initialized = true;
        state.error = error;
      });
    }
  }

  Future<String> _resolveUid() async {
    final cached = _uid;
    if (cached != null) return cached;
    final profile = await ref.read(onlineUserProfileProvider.future);
    final uid = profile.uid.toString();
    _uid = uid;
    if (ref.read(appModeProvider) != AppMode.qq) {
      _userTotal ??= profile.follows;
    }
    return uid;
  }

  Future<void> _loadUsers({bool reset = false}) async {
    final state = _users;
    if (reset) setState(state.reset);
    if (state.loading || !state.hasMore) return;
    setState(() {
      state.loading = true;
      state.error = null;
    });
    try {
      final uid = await _resolveUid();
      final page = await ref.read(
        onlineFollowedUsersPageProvider((
          uid: uid,
          page: state.page,
          limit: _pageSize,
        )).future,
      );
      if (!mounted) return;
      setState(() {
        state.items.addAll(page.users);
        state.page += 1;
        state.hasMore = page.hasMore;
        state.loading = false;
        state.initialized = true;
        _userTotal = page.total ?? _userTotal;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        state.loading = false;
        state.initialized = true;
        state.error = error;
      });
    }
  }

  Future<void> _refresh() async {
    if (_tab == _FollowTab.all) {
      await Future.wait<void>(<Future<void>>[
        _loadArtists(reset: true),
        _loadUsers(reset: true),
      ]);
    } else if (_tab == _FollowTab.artists) {
      await _loadArtists(reset: true);
    } else {
      await _loadUsers(reset: true);
    }
  }

  void _switchTab(int index) {
    final next = _FollowTab.values[index];
    if (next == _tab) return;
    setState(() => _tab = next);
    if (next == _FollowTab.all) {
      if (!_artists.initialized) _loadArtists();
      if (!_users.initialized) _loadUsers();
    } else if (next == _FollowTab.artists && !_artists.initialized) {
      _loadArtists();
    } else if (next == _FollowTab.users && !_users.initialized) {
      _loadUsers();
    }
  }

  void _showUndo(String message, [Future<void> Function()? onUndo]) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        duration: const Duration(seconds: 5),
        action: onUndo == null
            ? null
            : SnackBarAction(
                label: '撤销',
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  unawaited(onUndo());
                },
              ),
      ),
    );
  }

  Future<bool> _unfollowArtist(int index) async {
    if (index < 0 || index >= _artists.items.length) return false;
    final artist = _artists.items[index];
    try {
      await ref
          .read(onlineActionsProvider)
          .setArtistFollow(artistId: artist.id, followed: false);
      if (!mounted) return false;
      setState(() {
        _artists.items.removeAt(index);
        _artistTotal = ((_artistTotal ?? _artists.items.length) - 1).clamp(
          0,
          1 << 31,
        );
      });
      _showUndo('已取消关注 ${artist.name}', () => _restoreArtist(artist, index));
      return true;
    } catch (error) {
      if (mounted) _showUndo('取消关注失败：$error');
      return false;
    }
  }

  Future<void> _restoreArtist(OnlineArtist artist, int index) async {
    try {
      await ref
          .read(onlineActionsProvider)
          .setArtistFollow(artistId: artist.id, followed: true);
      if (!mounted) return;
      setState(() {
        if (!_artists.items.any((item) => item.id == artist.id)) {
          _artists.items.insert(index.clamp(0, _artists.items.length), artist);
        }
        _artistTotal = ((_artistTotal ?? _artists.items.length) + 1);
      });
    } catch (error) {
      if (mounted) _showUndo('恢复关注失败：$error');
    }
  }

  Future<bool> _unfollowUser(int index) async {
    if (index < 0 || index >= _users.items.length) return false;
    final user = _users.items[index];
    try {
      await ref
          .read(onlineActionsProvider)
          .setUserFollow(userId: user.id, followed: false);
      if (!mounted) return false;
      setState(() => _users.items.removeAt(index));
      _showUndo('已取消关注 ${user.nickname}', () => _restoreUser(user, index));
      return true;
    } catch (error) {
      if (mounted) _showUndo('取消关注失败：$error');
      return false;
    }
  }

  Future<void> _restoreUser(OnlineFollowUser user, int index) async {
    try {
      await ref
          .read(onlineActionsProvider)
          .setUserFollow(userId: user.id, followed: true);
      if (!mounted) return;
      setState(() {
        if (!_users.items.any((item) => item.id == user.id)) {
          _users.items.insert(index.clamp(0, _users.items.length), user);
        }
        _userTotal = ((_userTotal ?? _users.items.length) + 1);
      });
    } catch (error) {
      if (mounted) _showUndo('恢复关注失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: '关注',
        onSearch: _toggleSearch,
        showLayout: false,
        actions: <Widget>[
          M3EIconButton(
            variant: M3EIconButtonVariant.standard,
            size: M3EIconButtonSize.sm,
            icon: const Icon(M3EIcons.search),
            tooltip: '搜索',
            onPressed: _toggleSearch,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppLayout.pageGutter,
                AppSpacing.sm,
                AppLayout.pageGutter,
                0,
              ),
              child: OnlineLocalSearchBar(
                controller: _searchController,
                hintText: '搜索关注的歌手或用户',
                onChanged: (value) => setState(() => _searchQuery = value),
                onClose: _toggleSearch,
              ),
            ),
          if (!_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppLayout.pageGutter,
                AppSpacing.sm,
                AppLayout.pageGutter,
                AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${_artistTotal ?? '—'} 歌手 · ${_userTotal ?? '—'} 用户',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: 210,
                    child: M3EButtonGroup(
                      type: M3EButtonGroupType.connected,
                      direction: Axis.horizontal,
                      shape: M3EButtonShape.round,
                      size: M3EButtonSize.sm,
                      style: M3EButtonStyle.tonal,
                      neighborSquish: true,
                      selectedIndex: _tab.index,
                      onSelectedIndexChanged: (int? index) {
                        if (index != null) _switchTab(index);
                      },
                      actions: const <M3EButtonGroupAction>[
                        M3EButtonGroupAction(label: Text('全部')),
                        M3EButtonGroupAction(label: Text('歌手')),
                        M3EButtonGroupAction(label: Text('用户')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _searching
                ? _buildAllContent(scheme, bottomInset)
                : switch (_tab) {
                    _FollowTab.all => _buildAllContent(scheme, bottomInset),
                    _FollowTab.artists => _buildArtistContent(
                      scheme,
                      bottomInset,
                    ),
                    _FollowTab.users => _buildUserContent(scheme, bottomInset),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildAllContent(M3EColorScheme scheme, double bottomInset) {
    final artists = _artists;
    final users = _users;
    final visibleArtists = _searching ? _visibleArtists : artists.items;
    final visibleUsers = _searching ? _visibleUsers : users.items;
    final bothEmpty = visibleArtists.isEmpty && visibleUsers.isEmpty;
    if (bothEmpty) {
      if (artists.error != null || users.error != null) {
        return AppEmptyState(
          title: '加载失败',
          message: '${artists.error ?? users.error}',
          icon: M3EIcons.error,
          action: M3EButton(
            style: M3EButtonStyle.tonal,
            onPressed: () {
              _loadArtists();
              _loadUsers();
            },
            child: const Text('重试'),
          ),
        );
      }
      if (!artists.initialized || !users.initialized) {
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
      if (_searching) {
        if (_artists.loading || _users.loading) {
          return const Center(
            child: m3e_core.M3EContainedLoadingIndicator(width: 48, height: 48),
          );
        }
        if (_searchQuery.trim().isNotEmpty) {
          return const AppEmptyState(
            title: '没有匹配结果',
            message: '换个关键词试试',
            icon: M3EIcons.search,
          );
        }
      }
      return const AppEmptyState(
        title: '还没有关注内容',
        message: '收藏歌手或关注用户后会显示在这里',
        icon: M3EIcons.people,
      );
    }

    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: _refresh,
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: ListView(
        controller: _allController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          24 + bottomInset,
        ),
        children: <Widget>[
          if (visibleArtists.isNotEmpty) ...<Widget>[
            _sectionTitle('歌手', scheme),
            _dismissibleList(
              scheme: scheme,
              itemCount: visibleArtists.length,
              onDismiss: (int index) =>
                  _unfollowArtist(artists.items.indexOf(visibleArtists[index])),
              onTap: (int index) => _openArtist(visibleArtists[index]),
              itemBuilder: (BuildContext context, int index) {
                final artist = visibleArtists[index];
                return _artistItem(context, scheme, artist);
              },
            ),
            if (!_searching && artists.hasMore) _loadingFooter(),
          ],
          if (visibleUsers.isNotEmpty) ...<Widget>[
            _sectionTitle('用户', scheme),
            _dismissibleList(
              scheme: scheme,
              itemCount: visibleUsers.length,
              onDismiss: (int index) =>
                  _unfollowUser(users.items.indexOf(visibleUsers[index])),
              onTap: (int index) => _openUser(visibleUsers[index]),
              itemBuilder: (BuildContext context, int index) {
                final user = visibleUsers[index];
                return _userItem(context, scheme, user);
              },
            ),
            if (!_searching && users.hasMore) _loadingFooter(),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, M3EColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      child: Text(
        title,
        style: M3ETheme.of(context).typeScale.titleSmall.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _artistItem(
    BuildContext context,
    M3EColorScheme scheme,
    OnlineArtist artist,
  ) {
    return m3e_core.M3EListItem(
      minHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: _roundAvatar(artist.coverUrl),
      headline: Text(artist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      supportingText: Text(
        _artistMeta(artist),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      headlineStyle: M3ETheme.of(
        context,
      ).typeScale.bodyLarge.copyWith(color: scheme.onSurface),
      supportingTextStyle: M3ETheme.of(
        context,
      ).typeScale.bodySmall.copyWith(color: scheme.onSurfaceVariant),
    );
  }

  Widget _userItem(
    BuildContext context,
    M3EColorScheme scheme,
    OnlineFollowUser user,
  ) {
    return m3e_core.M3EListItem(
      minHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: _roundAvatar(user.avatarUrl),
      headline: Text(
        user.nickname,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      supportingText: Text(
        _userMeta(user),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      headlineStyle: M3ETheme.of(
        context,
      ).typeScale.bodyLarge.copyWith(color: scheme.onSurface),
      supportingTextStyle: M3ETheme.of(
        context,
      ).typeScale.bodySmall.copyWith(color: scheme.onSurfaceVariant),
    );
  }

  void _openArtist(OnlineArtist artist) {
    pushMobileRootPage(
      context,
      OnlineArtistDetailPage(
        artistId: artist.id,
        fallbackName: artist.name,
        fallbackCover: artist.coverUrl,
      ),
      name: MobileRoutes.libraryArtists,
    );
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

  Widget _buildArtistContent(M3EColorScheme scheme, double bottomInset) {
    final state = _artists;
    if (!state.initialized) {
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
    if (state.error != null && state.items.isEmpty) {
      return AppEmptyState(
        title: '加载失败',
        message: '$state.error',
        icon: M3EIcons.error,
        action: M3EButton(
          style: M3EButtonStyle.tonal,
          onPressed: _loadArtists,
          child: const Text('重试'),
        ),
      );
    }
    if (state.items.isEmpty) {
      return const AppEmptyState(
        title: '还没有收藏的歌手',
        message: '收藏歌手后会显示在这里',
        icon: M3EIcons.person,
      );
    }
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: _refresh,
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: ListView(
        controller: state.controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          24 + bottomInset,
        ),
        children: <Widget>[
          _dismissibleList(
            scheme: scheme,
            itemCount: state.items.length,
            onDismiss: _unfollowArtist,
            onTap: (int index) => _openArtist(state.items[index]),
            itemBuilder: (BuildContext context, int index) {
              final artist = state.items[index];
              return m3e_core.M3EListItem(
                minHeight: 64,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                leading: _roundAvatar(artist.coverUrl),
                headline: Text(
                  artist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                supportingText: Text(
                  _artistMeta(artist),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                headlineStyle: M3ETheme.of(
                  context,
                ).typeScale.bodyLarge.copyWith(color: scheme.onSurface),
                supportingTextStyle: M3ETheme.of(
                  context,
                ).typeScale.bodySmall.copyWith(color: scheme.onSurfaceVariant),
              );
            },
          ),
          if (state.hasMore) _loadingFooter(),
        ],
      ),
    );
  }

  Widget _buildUserContent(M3EColorScheme scheme, double bottomInset) {
    final state = _users;
    if (!state.initialized) {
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
    if (state.error != null && state.items.isEmpty) {
      return AppEmptyState(
        title: '加载失败',
        message: '$state.error',
        icon: M3EIcons.error,
        action: M3EButton(
          style: M3EButtonStyle.tonal,
          onPressed: _loadUsers,
          child: const Text('重试'),
        ),
      );
    }
    if (state.items.isEmpty) {
      return const AppEmptyState(
        title: '还没有关注的用户',
        message: '关注用户后会显示在这里',
        icon: M3EIcons.people,
      );
    }
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: _refresh,
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: ListView(
        controller: state.controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          24 + bottomInset,
        ),
        children: <Widget>[
          _dismissibleList(
            scheme: scheme,
            itemCount: state.items.length,
            onDismiss: _unfollowUser,
            onTap: (int index) => _openUser(state.items[index]),
            itemBuilder: (BuildContext context, int index) {
              final user = state.items[index];
              return m3e_core.M3EListItem(
                minHeight: 64,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                leading: _roundAvatar(user.avatarUrl),
                headline: Text(
                  user.nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                supportingText: Text(
                  _userMeta(user),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                headlineStyle: M3ETheme.of(
                  context,
                ).typeScale.bodyLarge.copyWith(color: scheme.onSurface),
                supportingTextStyle: M3ETheme.of(
                  context,
                ).typeScale.bodySmall.copyWith(color: scheme.onSurfaceVariant),
              );
            },
          ),
          if (state.hasMore) _loadingFooter(),
        ],
      ),
    );
  }

  Widget _dismissibleList({
    required M3EColorScheme scheme,
    required int itemCount,
    required Future<bool> Function(int index) onDismiss,
    required Widget Function(BuildContext context, int index) itemBuilder,
    void Function(int index)? onTap,
  }) {
    final containerColor = Color.alphaBlend(
      scheme.secondaryContainer.withValues(alpha: 0.55),
      scheme.surface,
    );
    final canUnfollow = ref.watch(appModeProvider) != AppMode.qq;
    return m3e_core.M3EDismissibleCardColumn(
      itemCount: itemCount,
      onTap: onTap,
      onDismiss: canUnfollow
          ? (int index, DismissDirection direction) => onDismiss(index)
          : null,
      style: m3e_core.M3EDismissibleCardStyle(
        direction: canUnfollow
            ? DismissDirection.endToStart
            : DismissDirection.none,
        color: containerColor,
        gap: 2,
        outerRadius: 24,
        innerRadius: 12,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: EdgeInsets.zero,
        autoExecutePrimaryOnFullSwipe: true,
        splashColor: scheme.onSurface.withValues(alpha: 0.12),
        highlightColor: scheme.onSurface.withValues(alpha: 0.08),
        secondaryActions: canUnfollow
            ? <m3e_core.M3ESwipeAction>[
                m3e_core.M3ESwipeAction(
                  icon: const Icon(M3EIcons.person_remove),
                  label: const Text('取消关注'),
                  isPrimary: true,
                  dismissOnTap: true,
                  backgroundColor: scheme.errorContainer,
                  foregroundColor: scheme.onErrorContainer,
                ),
              ]
            : null,
      ),
      itemBuilder: itemBuilder,
    );
  }

  Widget _roundAvatar(String? url) {
    return M3EShapeContainer.circle(
      width: 52,
      height: 52,
      child: OnlineCover(url: url, size: 52, borderRadius: BorderRadius.zero),
    );
  }

  Widget _loadingFooter() {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: m3e_core.M3EContainedLoadingIndicator(
          width: 36,
          height: 36,
          shapes: <m3e_core.Shapes>[
            m3e_core.Shapes.pill,
            m3e_core.Shapes.c4SidedCookie,
          ],
        ),
      ),
    );
  }

  String _artistMeta(OnlineArtist artist) {
    final parts = <String>[
      if (artist.aliases.isNotEmpty) artist.aliases.join(' / '),
      if (artist.albumCount > 0) '${artist.albumCount} 张专辑',
      if (artist.trackCount > 0) '${artist.trackCount} 首歌曲',
    ];
    return parts.isEmpty ? '网易云歌手' : parts.join(' · ');
  }

  String _userMeta(OnlineFollowUser user) {
    final signature = user.signature.trim();
    final counts = '${user.follows} 关注 · ${user.followeds} 粉丝';
    return signature.isEmpty ? counts : '$signature · $counts';
  }
}
