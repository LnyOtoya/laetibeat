import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/app_mode.dart';
import 'package:laetibeat/pages/expressive/desktop/desktop_navigation.dart';

void main() {
  test('netease desktop sidebar keeps playback queue out of navigation', () {
    final groups = desktopSidebarGroupsFor(AppMode.netease);
    final destinations = groups
        .expand((group) => group.items)
        .map((item) => item.destination)
        .toList(growable: false);

    expect(groups, hasLength(3));
    expect(
      destinations,
      containsAll(<DesktopDestination>[
        DesktopDestination.home,
        DesktopDestination.search,
        DesktopDestination.library,
        DesktopDestination.recent,
        DesktopDestination.followedArtists,
        DesktopDestination.savedAlbums,
        DesktopDestination.likedSongs,
        DesktopDestination.createdPlaylists,
      ]),
    );
    expect(
      destinations,
      isNot(contains(DesktopDestination.settings)),
      reason: '设置由顶部栏进入，不放进侧栏目的地',
    );
  });

  test(
    'netease playlist group only contains liked songs and created playlists',
    () {
      final groups = desktopSidebarGroupsFor(AppMode.netease);
      final playlistGroup = groups.last;

      expect(playlistGroup.title, '播放列表');
      expect(
        playlistGroup.items.map((item) => item.destination),
        <DesktopDestination>[
          DesktopDestination.likedSongs,
          DesktopDestination.createdPlaylists,
        ],
      );
    },
  );

  test('local mode only exposes primary desktop navigation for now', () {
    final groups = desktopSidebarGroupsFor(AppMode.local);

    expect(groups, hasLength(1));
    expect(
      groups.single.items.map((item) => item.destination),
      <DesktopDestination>[
        DesktopDestination.home,
        DesktopDestination.search,
        DesktopDestination.library,
      ],
    );
    expect(
      desktopDestinationAvailable(AppMode.local, DesktopDestination.recent),
      isFalse,
    );
    expect(
      desktopDestinationAvailable(AppMode.local, DesktopDestination.settings),
      isTrue,
    );
  });
}
