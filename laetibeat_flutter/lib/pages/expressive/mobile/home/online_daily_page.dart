import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/online/online_provider.dart';
import '../../../../features/online/online_settings.dart';
import '../library/online/online_detail_pages.dart';
import '../library/playlists/playlist_dialogs.dart';

/// 网易云每日推荐，复用媒体库在线歌单详情的歌曲列表样式。
class OnlineDailyPage extends ConsumerStatefulWidget {
  const OnlineDailyPage({super.key});

  @override
  ConsumerState<OnlineDailyPage> createState() => _OnlineDailyPageState();
}

class _OnlineDailyPageState extends ConsumerState<OnlineDailyPage> {
  bool _creating = false;
  bool _created = false;

  @override
  Widget build(BuildContext context) {
    final daily = ref.watch(onlineDailySongsProvider);
    final tracks = daily.value ?? const <rust.UiTrack>[];
    return OnlineTracksScaffold(
      title: '今日推荐',
      subtitle: '您可能会喜欢的歌曲',
      coverUrl: tracks.firstOrNull?.coverId,
      source: 'netease',
      isFavorite: _created,
      onFavorite: tracks.isEmpty
          ? null
          : () => unawaited(_collectAsPlaylist(tracks)),
      loadPage: (WidgetRef pageRef, int offset, int limit) async {
        final all = await pageRef.read(onlineDailySongsProvider.future);
        return all.skip(offset).take(limit).toList(growable: false);
      },
    );
  }

  Future<void> _collectAsPlaylist(List<rust.UiTrack> tracks) async {
    if (_creating) return;
    if (_created) {
      _showMessage('今天已经收藏过今日推荐了');
      return;
    }
    final name = await showPlaylistNameDialog(
      context,
      initialName: _defaultPlaylistName(),
      title: '收藏为歌单',
    );
    if (!mounted || name == null || name.trim().isEmpty) return;

    final playlistName = name.trim();
    setState(() => _creating = true);
    _showMessage('正在创建歌单…');
    try {
      final baseUrl = ref.read(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('当前模式 sidecar 未启动');
      }
      final token = await ref.read(onlineTokenProvider.future);
      await rust_online.onlineCreateNeteasePlaylist(
        baseUrl: baseUrl,
        token: token,
        name: playlistName,
        trackIds: tracks.map(onlinePlatformId).toList(growable: false),
      );
      ref.invalidate(onlineCreatedPlaylistsPageProvider);
      ref.invalidate(onlineUserPlaylistsProvider);
      if (!mounted) return;
      setState(() => _created = true);
      _showMessage('已收藏为歌单：$playlistName');
    } catch (error) {
      if (mounted) _showMessage('创建歌单失败：$error');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  String _defaultPlaylistName() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '今日推荐${now.year}-${two(now.month)}-${two(now.day)}';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    M3ESnackbar.show(context, message: message);
  }
}
