import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../app/app_mode.dart';

/// 桌面端内容目的地。
///
/// 这些目的地只描述桌面端内容区，不等同于移动端的 [AppDestination]。
/// 侧栏是否展示某一项由当前 [AppMode] 决定。
enum DesktopDestination {
  home,
  search,
  library,
  recent,
  followedArtists,
  savedAlbums,
  likedSongs,
  createdPlaylists,
  settings,
}

extension DesktopDestinationX on DesktopDestination {
  String get label => switch (this) {
    DesktopDestination.home => '首页',
    DesktopDestination.search => '搜索',
    DesktopDestination.library => '音乐库',
    DesktopDestination.recent => '最近播放',
    DesktopDestination.followedArtists => '关注的艺术家',
    DesktopDestination.savedAlbums => '收藏的专辑',
    DesktopDestination.likedSongs => '我喜欢的音乐',
    DesktopDestination.createdPlaylists => '创建的歌单',
    DesktopDestination.settings => '设置',
  };

  IconData get icon => switch (this) {
    DesktopDestination.home => M3EIcons.home,
    DesktopDestination.search => M3EIcons.search,
    DesktopDestination.library => M3EIcons.library_music,
    DesktopDestination.recent => M3EIcons.history,
    DesktopDestination.followedArtists => M3EIcons.people,
    DesktopDestination.savedAlbums => M3EIcons.album,
    DesktopDestination.likedSongs => M3EIcons.favorite,
    DesktopDestination.createdPlaylists => M3EIcons.playlist_play,
    DesktopDestination.settings => M3EIcons.settings,
  };

  bool get isPrimary =>
      this == DesktopDestination.home ||
      this == DesktopDestination.search ||
      this == DesktopDestination.library;
}

class DesktopSidebarItem {
  const DesktopSidebarItem({
    required this.destination,
    required this.label,
    required this.icon,
  });

  final DesktopDestination destination;
  final String label;
  final IconData icon;
}

class DesktopSidebarGroup {
  const DesktopSidebarGroup({required this.title, required this.items});

  final String title;
  final List<DesktopSidebarItem> items;
}

/// 当前模式下的桌面侧栏分组。
///
/// 第一阶段只有网易云模式提供完整的个人内容；本地 / Subsonic / QQ
/// 暂时只展示一级导航，避免出现无法工作的空入口。
List<DesktopSidebarGroup> desktopSidebarGroupsFor(AppMode mode) {
  const primary = DesktopSidebarGroup(
    title: '浏览',
    items: <DesktopSidebarItem>[
      DesktopSidebarItem(
        destination: DesktopDestination.home,
        label: '首页',
        icon: M3EIcons.home,
      ),
      DesktopSidebarItem(
        destination: DesktopDestination.search,
        label: '搜索',
        icon: M3EIcons.search,
      ),
      DesktopSidebarItem(
        destination: DesktopDestination.library,
        label: '音乐库',
        icon: M3EIcons.library_music,
      ),
    ],
  );

  return switch (mode) {
    AppMode.netease => const <DesktopSidebarGroup>[
      primary,
      DesktopSidebarGroup(
        title: '我的音乐',
        items: <DesktopSidebarItem>[
          DesktopSidebarItem(
            destination: DesktopDestination.recent,
            label: '最近播放',
            icon: M3EIcons.history,
          ),
          DesktopSidebarItem(
            destination: DesktopDestination.followedArtists,
            label: '关注的艺术家',
            icon: M3EIcons.people,
          ),
          DesktopSidebarItem(
            destination: DesktopDestination.savedAlbums,
            label: '收藏的专辑',
            icon: M3EIcons.album,
          ),
        ],
      ),
      DesktopSidebarGroup(
        title: '播放列表',
        items: <DesktopSidebarItem>[
          DesktopSidebarItem(
            destination: DesktopDestination.likedSongs,
            label: '我喜欢的音乐',
            icon: M3EIcons.favorite,
          ),
          DesktopSidebarItem(
            destination: DesktopDestination.createdPlaylists,
            label: '创建的歌单',
            icon: M3EIcons.playlist_play,
          ),
        ],
      ),
    ],
    AppMode.local ||
    AppMode.subsonic ||
    AppMode.qq => const <DesktopSidebarGroup>[primary],
  };
}

bool desktopDestinationAvailable(AppMode mode, DesktopDestination destination) {
  if (destination == DesktopDestination.settings) return true;
  for (final group in desktopSidebarGroupsFor(mode)) {
    for (final item in group.items) {
      if (item.destination == destination) return true;
    }
  }
  return false;
}

DesktopDestination desktopInitialDestinationFor(AppMode mode) =>
    DesktopDestination.home;
