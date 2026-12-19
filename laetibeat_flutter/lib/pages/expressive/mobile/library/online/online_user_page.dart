import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../app/app_mode.dart';
import '../../../../../features/online/online_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import 'online_artist_page.dart';
import 'online_detail_pages.dart';
import 'online_widgets.dart';

enum _UserPlaylistKind { created, collected }

class OnlineUserDetailPage extends ConsumerStatefulWidget {
  const OnlineUserDetailPage({
    super.key,
    required this.uid,
    this.fallbackName,
    this.fallbackAvatar,
  });

  final String uid;
  final String? fallbackName;
  final String? fallbackAvatar;

  @override
  ConsumerState<OnlineUserDetailPage> createState() =>
      _OnlineUserDetailPageState();
}

class _OnlineUserDetailPageState extends ConsumerState<OnlineUserDetailPage> {
  bool _followBusy = false;

  Future<void> _toggleFollow(OnlineUserDetail user) async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    try {
      await ref
          .read(onlineActionsProvider)
          .setUserFollow(userId: widget.uid, followed: !user.followed);
      ref.invalidate(onlineUserDetailProvider(widget.uid));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('关注操作失败：$error'),
          persist: false,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final detailAsync = ref.watch(onlineUserDetailProvider(widget.uid));

    return detailAsync.when(
      loading: () => Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppPageBar.detail(title: widget.fallbackName ?? '用户'),
        body: const Center(
          child: m3e_core.M3EContainedLoadingIndicator(
            width: 56,
            height: 56,
            shapes: <m3e_core.Shapes>[
              m3e_core.Shapes.softBurst,
              m3e_core.Shapes.pill,
              m3e_core.Shapes.c4SidedCookie,
            ],
          ),
        ),
      ),
      error: (Object error, StackTrace stack) => Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppPageBar.detail(title: widget.fallbackName ?? '用户'),
        body: AppEmptyState(
          title: '用户资料加载失败',
          message: '$error',
          icon: M3EIcons.error,
          action: M3EButton(
            style: M3EButtonStyle.tonal,
            onPressed: () =>
                ref.invalidate(onlineUserDetailProvider(widget.uid)),
            child: const Text('重试'),
          ),
        ),
      ),
      data: (OnlineUserDetail user) {
        if (user.isArtistAccount) {
          final artistAsync = ref.watch(onlineUserArtistProvider(widget.uid));
          if (artistAsync.value != null) {
            final artist = artistAsync.value!;
            return OnlineArtistDetailPage(
              artistId: artist.id,
              fallbackName: artist.name,
              fallbackCover: artist.coverUrl,
            );
          }
          if (artistAsync.isLoading) {
            return Scaffold(
              backgroundColor: scheme.surface,
              appBar: AppPageBar.detail(title: user.nickname),
              body: const Center(
                child: m3e_core.M3EContainedLoadingIndicator(
                  width: 56,
                  height: 56,
                ),
              ),
            );
          }
        }
        return _buildUserPage(context, ref, user);
      },
    );
  }

  Widget _buildUserPage(
    BuildContext context,
    WidgetRef ref,
    OnlineUserDetail user,
  ) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final playlistsAsync = ref.watch(
      onlineUserPlaylistsPageProvider((uid: widget.uid, page: 1, limit: 100)),
    );
    final playlists =
        playlistsAsync.value?.playlists ?? const <OnlineUserPlaylistEntry>[];
    final created = playlists
        .where((item) => item.isCreatedBy(widget.uid))
        .take(5)
        .toList(growable: false);
    final collected = playlists
        .where((item) => item.isCollectedBy(widget.uid))
        .take(5)
        .toList(growable: false);
    final name = user.nickname.trim().isNotEmpty
        ? user.nickname
        : (widget.fallbackName ?? '用户');
    final description = user.signature.trim().isNotEmpty
        ? user.signature.trim()
        : user.description.trim();

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.detail(title: name),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppLayout.pageGutter,
          AppSpacing.lg,
          AppLayout.pageGutter,
          AppSpacing.xxl + bottomInset,
        ),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              M3EShapeContainer.circle(
                width: 92,
                height: 92,
                child: OnlineCover(
                  url: user.avatarUrl ?? widget.fallbackAvatar,
                  size: 92,
                  borderRadius: BorderRadius.zero,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.headlineSmall.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (description.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodySmall.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _UserStatChip(
                label: '关注 ${_compactCount(user.follows)}',
                scheme: scheme,
              ),
              _UserStatChip(
                label: '粉丝 ${_compactCount(user.followeds)}',
                scheme: scheme,
              ),
              if (user.friends > 0)
                _UserStatChip(
                  label: '好友 ${_compactCount(user.friends)}',
                  scheme: scheme,
                ),
              if (user.gender.trim().isNotEmpty && user.gender.trim() != '未知')
                _UserStatChip(label: user.gender.trim(), scheme: scheme),
              if (user.constellation.trim().isNotEmpty)
                _UserStatChip(label: user.constellation.trim(), scheme: scheme),
              if (user.playlistCount > 0)
                _UserStatChip(
                  label: '歌单 ${user.playlistCount}',
                  scheme: scheme,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              if (ref.watch(appModeProvider) != AppMode.qq)
                M3EButton(
                  style: user.followed
                      ? M3EButtonStyle.tonal
                      : M3EButtonStyle.filled,
                  shape: M3EButtonShape.round,
                  onPressed: _followBusy ? null : () => _toggleFollow(user),
                  child: Text(
                    _followBusy ? '处理中' : (user.followed ? '已关注' : '关注'),
                  ),
                ),
              if (!user.isArtistAccount) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                M3EButton.icon(
                  style: M3EButtonStyle.tonal,
                  shape: M3EButtonShape.round,
                  onPressed: () => pushMobileRootPage(
                    context,
                    OnlineUserChatPage(
                      uid: widget.uid,
                      nickname: name,
                      avatarUrl: user.avatarUrl,
                    ),
                    name: MobileRoutes.onlineUserChat,
                  ),
                  icon: const Icon(M3EIcons.chat_bubble_outline),
                  label: const Text('私信'),
                ),
              ],
            ],
          ),
          if (created.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            _UserSection(
              title: '创建的歌单',
              onMore: () =>
                  _openPlaylists(context, _UserPlaylistKind.created, '创建的歌单'),
              child: _UserPlaylistRow(
                playlists: created,
                uid: widget.uid,
                onMore: () =>
                    _openPlaylists(context, _UserPlaylistKind.created, '创建的歌单'),
              ),
            ),
          ],
          if (collected.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            _UserSection(
              title: '收藏的歌单',
              onMore: () =>
                  _openPlaylists(context, _UserPlaylistKind.collected, '收藏的歌单'),
              child: _UserPlaylistRow(
                playlists: collected,
                uid: widget.uid,
                onMore: () => _openPlaylists(
                  context,
                  _UserPlaylistKind.collected,
                  '收藏的歌单',
                ),
              ),
            ),
          ],
          if (!playlistsAsync.isLoading && created.isEmpty && collected.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.xl),
              child: Center(child: Text('暂无公开歌单')),
            ),
        ],
      ),
    );
  }

  void _openPlaylists(
    BuildContext context,
    _UserPlaylistKind kind,
    String title,
  ) {
    pushMobileRootPage(
      context,
      OnlineUserPlaylistsPage(uid: widget.uid, kind: kind, title: title),
      name: MobileRoutes.libraryArtists,
    );
  }
}

class OnlineUserPlaylistsPage extends ConsumerWidget {
  const OnlineUserPlaylistsPage({
    super.key,
    required this.uid,
    required this.kind,
    required this.title,
  });

  final String uid;
  final _UserPlaylistKind kind;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final async = ref.watch(
      onlineUserPlaylistsPageProvider((uid: uid, page: 1, limit: 100)),
    );
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: title),
      body: async.when(
        loading: () => const Center(
          child: m3e_core.M3EContainedLoadingIndicator(width: 56, height: 56),
        ),
        error: (Object error, StackTrace stack) => AppEmptyState(
          title: '歌单加载失败',
          message: '$error',
          icon: M3EIcons.error,
        ),
        data: (OnlineUserPlaylistPage page) {
          final items = page.playlists
              .where(
                (item) => kind == _UserPlaylistKind.created
                    ? item.isCreatedBy(uid)
                    : item.isCollectedBy(uid),
              )
              .toList(growable: false);
          if (items.isEmpty) {
            return const AppEmptyState(
              title: '暂无歌单',
              icon: M3EIcons.queue_music,
            );
          }
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.md,
              AppLayout.pageGutter,
              24 + bottomInset,
            ),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.74,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
            ),
            itemBuilder: (BuildContext context, int index) {
              final playlist = items[index];
              return _UserPlaylistCard(
                playlist: playlist,
                onTap: () => pushMobileRootPage(
                  context,
                  OnlinePlaylistDetailPage(
                    playlist: _playlistFromEntry(
                      playlist,
                      ref.read(appModeProvider).hostId ?? 'netease',
                    ),
                    origin: playlist.isCreatedBy(uid)
                        ? OnlinePlaylistOrigin.created
                        : OnlinePlaylistOrigin.collected,
                    ownedByViewer: false,
                  ),
                  name: MobileRoutes.libraryPlaylists,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class OnlineUserChatPage extends ConsumerStatefulWidget {
  const OnlineUserChatPage({
    super.key,
    required this.uid,
    required this.nickname,
    this.avatarUrl,
  });

  final String uid;
  final String nickname;
  final String? avatarUrl;

  @override
  ConsumerState<OnlineUserChatPage> createState() => _OnlineUserChatPageState();
}

class _OnlineUserChatPageState extends ConsumerState<OnlineUserChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  bool _didAutoScroll = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(onlineActionsProvider)
          .sendPrivateMessage(userId: widget.uid, message: text);
      _controller.clear();
      ref.invalidate(onlinePrivateHistoryProvider(widget.uid));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (_scrollController.hasClients) {
        unawaited(
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('发送失败：$error'),
          persist: false,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  List<Object> _buildChatEntries(List<OnlinePrivateMessage> messages) {
    final visible = messages.reversed.toList(growable: false);
    final entries = <Object>[];
    DateTime? previous;
    for (final message in visible) {
      final timestamp = _chatTimestamp(message.time);
      final label = _chatTimeLabel(timestamp, previous);
      if (label != null) entries.add(label);
      entries.add(message);
      previous = timestamp;
    }
    return entries;
  }

  DateTime _chatTimestamp(int value) {
    final millis = value > 1000000000000 ? value : value * 1000;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  String? _chatTimeLabel(DateTime timestamp, DateTime? previous) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(timestamp.year, timestamp.month, timestamp.day);
    if (previous == null || !_sameChatDay(previous, timestamp)) {
      if (day == today) return '今天';
      if (day == today.subtract(const Duration(days: 1))) return '昨天';
      if (timestamp.year == now.year) {
        return '${timestamp.month}月${timestamp.day}日';
      }
      return '${timestamp.year}年${timestamp.month}月${timestamp.day}日';
    }
    final gap = timestamp.difference(previous);
    if (gap < const Duration(minutes: 30)) return null;
    final ago = now.difference(timestamp);
    if (!ago.isNegative && ago < const Duration(minutes: 1)) return '刚刚';
    if (!ago.isNegative && ago < const Duration(hours: 1)) {
      return '${ago.inMinutes}分钟前';
    }
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  bool _sameChatDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final history = ref.watch(onlinePrivateHistoryProvider(widget.uid));
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: widget.nickname),
      body: Column(
        children: <Widget>[
          Expanded(
            child: history.when(
              loading: () => const Center(
                child: m3e_core.M3EContainedLoadingIndicator(
                  width: 48,
                  height: 48,
                ),
              ),
              error: (Object error, StackTrace stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text('私信加载失败：$error', textAlign: TextAlign.center),
                ),
              ),
              data: (List<OnlinePrivateMessage> messages) {
                if (messages.isEmpty) {
                  return const Center(child: Text('还没有私信，打个招呼吧'));
                }
                final entries = _buildChatEntries(messages);
                if (!_didAutoScroll) {
                  _didAutoScroll = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || !_scrollController.hasClients) return;
                    _scrollController.jumpTo(
                      _scrollController.position.maxScrollExtent,
                    );
                  });
                }
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: entries.length,
                  itemBuilder: (BuildContext context, int index) {
                    final entry = entries[index];
                    if (entry is String) {
                      return _ChatTimeSeparator(
                        label: entry,
                        theme: theme,
                        scheme: scheme,
                      );
                    }
                    final message = entry as OnlinePrivateMessage;
                    final mine = message.fromUserId != widget.uid;
                    return _MessageBubble(
                      message: message,
                      mine: mine,
                      scheme: scheme,
                      theme: theme,
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: '发消息',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.md,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  m3e_core.M3EFloatingActionButton(
                    size: m3e_core.M3EFloatingActionButtonSize.small,
                    shape: m3e_core.M3EButtonShape.round,
                    onPressed: _sending ? null : _send,
                    tooltip: '发送',
                    elevation: 0,
                    containerColor: scheme.primary,
                    contentColor: scheme.onPrimary,
                    child: Icon(M3EIcons.send, size: 20),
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

class _ChatTimeSeparator extends StatelessWidget {
  const _ChatTimeSeparator({
    required this.label,
    required this.theme,
    required this.scheme,
  });

  final String label;
  final M3EThemeData theme;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Text(
          label,
          style: theme.typeScale.labelMedium.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.mine,
    required this.scheme,
    required this.theme,
  });

  final OnlinePrivateMessage message;
  final bool mine;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final isText = message.kind == 'text' || message.kind == 'unknown';
    if (!isText) {
      return _ShareMessageBubble(
        message: message,
        mine: mine,
        scheme: scheme,
        theme: theme,
      );
    }
    final text = message.text.trim().isNotEmpty
        ? message.text
        : message.content;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: mine ? scheme.primaryContainer : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Text(
          text,
          style: theme.typeScale.bodyMedium.copyWith(
            color: mine ? scheme.onPrimaryContainer : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _ShareMessageBubble extends ConsumerWidget {
  const _ShareMessageBubble({
    required this.message,
    required this.mine,
    required this.scheme,
    required this.theme,
  });

  final OnlinePrivateMessage message;
  final bool mine;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  bool get _canOpen {
    if (message.kind == 'song') return message.track != null;
    return message.targetId.isNotEmpty &&
        (message.kind == 'playlist' || message.kind == 'album');
  }

  void _open(BuildContext context, WidgetRef ref) {
    if (!_canOpen) return;
    if (message.kind == 'song') {
      final track = message.track;
      if (track != null) {
        ref
            .read(playerProvider.notifier)
            .load(
              <rust.UiTrack>[track],
              0,
              source: onlineSourceLabel(
                ref.read(appModeProvider).hostId ?? 'netease',
              ),
            );
      }
      return;
    }
    if (message.kind == 'playlist') {
      final source = ref.read(appModeProvider).hostId ?? 'netease';
      pushMobileRootPage(
        context,
        OnlinePlaylistDetailPage(
          playlist: rust_online.UiOnlinePlaylist(
            source: source,
            id: message.targetId,
            name: message.shareName,
            coverUrl: message.shareCoverUrl,
            trackCount: 0,
            playCount: BigInt.zero,
            creator: message.shareSubtitle,
          ),
          origin: OnlinePlaylistOrigin.unknown,
          ownedByViewer: false,
        ),
        name: MobileRoutes.libraryPlaylists,
      );
      return;
    }
    if (message.kind == 'album') {
      pushMobileRootPage(
        context,
        OnlineAlbumDetailPage(
          album: rust_online.UiOnlineAlbum(
            source: ref.read(appModeProvider).hostId ?? 'netease',
            id: message.targetId,
            name: message.shareName,
            coverUrl: message.shareCoverUrl,
            trackCount: 0,
            artist: message.shareSubtitle,
          ),
        ),
        name: MobileRoutes.libraryAlbums,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = message.shareName.trim().isNotEmpty
        ? message.shareName
        : (message.track?.title.trim().isNotEmpty == true
              ? message.track!.title
              : message.shareTitle);
    final subtitle = message.shareSubtitle.trim().isNotEmpty
        ? message.shareSubtitle
        : (message.track?.artist ?? '');
    final coverUrl = message.shareCoverUrl?.trim().isNotEmpty == true
        ? message.shareCoverUrl
        : message.track?.coverId;
    final label = message.shareTitle.trim().isNotEmpty
        ? message.shareTitle
        : '分享内容';
    final card = Container(
      width: 300,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Row(
        children: <Widget>[
          OnlineCover(
            url: coverUrl,
            size: 64,
            borderRadius: BorderRadius.circular(16),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.labelSmall.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodyMedium.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_canOpen) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            Icon(
              M3EIcons.chevron_right,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            onTap: _canOpen ? () => _open(context, ref) : null,
            child: card,
          ),
        ),
      ),
    );
  }
}

class _UserStatChip extends StatelessWidget {
  const _UserStatChip({required this.label, required this.scheme});

  final String label;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Text(
        label,
        style: M3ETheme.of(
          context,
        ).typeScale.labelMedium.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _UserSection extends StatelessWidget {
  const _UserSection({
    required this.title,
    required this.onMore,
    required this.child,
  });

  final String title;
  final VoidCallback onMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: theme.typeScale.titleLarge.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            M3EButton(
              style: M3EButtonStyle.tonal,
              shape: M3EButtonShape.round,
              onPressed: onMore,
              child: const Text('查看更多'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

class _UserPlaylistRow extends ConsumerWidget {
  const _UserPlaylistRow({
    required this.playlists,
    required this.uid,
    required this.onMore,
  });

  final List<OnlineUserPlaylistEntry> playlists;
  final String uid;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 184,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: playlists.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (BuildContext context, int index) {
          final playlist = playlists[index];
          return SizedBox(
            width: 124,
            child: _UserPlaylistCard(
              playlist: playlist,
              onTap: () => pushMobileRootPage(
                context,
                OnlinePlaylistDetailPage(
                  playlist: _playlistFromEntry(
                    playlist,
                    ref.read(appModeProvider).hostId ?? 'netease',
                  ),
                  origin: playlist.isCreatedBy(uid)
                      ? OnlinePlaylistOrigin.created
                      : OnlinePlaylistOrigin.collected,
                  ownedByViewer: false,
                ),
                name: MobileRoutes.libraryPlaylists,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _UserPlaylistCard extends StatelessWidget {
  const _UserPlaylistCard({required this.playlist, required this.onTap});

  final OnlineUserPlaylistEntry playlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return OnlineCover(
                  url: playlist.coverUrl,
                  size: constraints.maxWidth,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.lg),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  playlist.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodyMedium.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${playlist.trackCount} 首',
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

rust_online.UiOnlinePlaylist _playlistFromEntry(
  OnlineUserPlaylistEntry entry,
  String source,
) {
  return rust_online.UiOnlinePlaylist(
    source: source,
    id: entry.id,
    name: entry.name,
    coverUrl: entry.coverUrl,
    trackCount: entry.trackCount,
    playCount: BigInt.from(entry.playCount),
    creator: entry.creator,
  );
}

String _compactCount(int value) {
  if (value >= 100000000) return '${(value / 100000000).toStringAsFixed(1)} 亿';
  if (value >= 10000) return '${(value / 10000).toStringAsFixed(1)} 万';
  return '$value';
}
