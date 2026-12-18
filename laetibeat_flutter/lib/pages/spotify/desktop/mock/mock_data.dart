import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;

enum MockKind { playlist, album, artist, liked, downloaded }

class MockTrack {
  const MockTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.color,
    this.liked = false,
    this.coverUrl,
    this.realTrack,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String duration;
  final Color color;
  final bool liked;
  final String? coverUrl;

  /// 真实数据模式下的网易云曲目；Mock 曲目为 null。
  final rust.UiTrack? realTrack;

  MockTrack copyWith({bool? liked}) => MockTrack(
    id: id,
    title: title,
    artist: artist,
    album: album,
    duration: duration,
    color: color,
    liked: liked ?? this.liked,
    coverUrl: coverUrl,
    realTrack: realTrack,
  );
}

class MockCollection {
  const MockCollection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.color,
    required this.icon,
    required this.tracks,
    this.coverUrl,
    this.onlineSource,
    this.ownedByViewer = false,
    this.description,
  });

  final String id;
  final String title;
  final String subtitle;
  final MockKind kind;
  final Color color;
  final IconData icon;
  final List<MockTrack> tracks;
  final String? coverUrl;

  /// 非空表示这是真实在线数据（歌单/专辑/艺术家），id 为在线 id。
  final String? onlineSource;

  /// 当前登录用户创建的歌单（可重命名/删除）。
  final bool ownedByViewer;

  /// 歌单简介（真实在线歌单）。
  final String? description;

  MockCollection withTracks(List<MockTrack> tracks) => MockCollection(
    id: id,
    title: title,
    subtitle: subtitle,
    kind: kind,
    color: color,
    icon: icon,
    tracks: tracks,
    coverUrl: coverUrl,
    onlineSource: onlineSource,
    ownedByViewer: ownedByViewer,
    description: description,
  );
}

class MockShelf {
  const MockShelf({
    required this.title,
    required this.items,
    this.showAll = true,
  });

  final String title;
  final List<MockCollection> items;
  final bool showAll;
}

const List<MockTrack> mockTracks = <MockTrack>[
  MockTrack(
    id: 't1',
    title: 'Midnight City Lights',
    artist: 'Nova Lane',
    album: 'After Hours',
    duration: '3:42',
    color: Color(0xFF533B6B),
    liked: true,
  ),
  MockTrack(
    id: 't2',
    title: 'Paper Planes',
    artist: 'The Wandering Hours',
    album: 'Open Skies',
    duration: '4:08',
    color: Color(0xFF2D4B63),
  ),
  MockTrack(
    id: 't3',
    title: 'Slow Motion',
    artist: 'Iris Bloom',
    album: 'Bloom',
    duration: '3:17',
    color: Color(0xFF5C3A3A),
    liked: true,
  ),
  MockTrack(
    id: 't4',
    title: 'Neon Rivers',
    artist: 'Kite Season',
    album: 'Nightdrive',
    duration: '2:58',
    color: Color(0xFF315C4A),
  ),
  MockTrack(
    id: 't5',
    title: 'Halfway Home',
    artist: 'June & The Pines',
    album: 'Long Way Round',
    duration: '3:54',
    color: Color(0xFF5A5230),
  ),
  MockTrack(
    id: 't6',
    title: 'Blue Hour',
    artist: 'Sora',
    album: 'Quiet Places',
    duration: '4:21',
    color: Color(0xFF3A3A5C),
    liked: true,
  ),
  MockTrack(
    id: 't7',
    title: 'Dancing in the Dark',
    artist: 'Velvet Static',
    album: 'Static',
    duration: '3:33',
    color: Color(0xFF60405A),
  ),
  MockTrack(
    id: 't8',
    title: 'Golden',
    artist: 'Marlow',
    album: 'Golden',
    duration: '3:05',
    color: Color(0xFF2F5555),
  ),
  MockTrack(
    id: 't9',
    title: 'Out of Reach',
    artist: 'The Wandering Hours',
    album: 'Open Skies',
    duration: '3:48',
    color: Color(0xFF533B6B),
  ),
  MockTrack(
    id: 't10',
    title: 'Fever Dream',
    artist: 'Nova Lane',
    album: 'After Hours',
    duration: '4:02',
    color: Color(0xFF2D4B63),
  ),
  MockTrack(
    id: 't11',
    title: 'Small Talk',
    artist: 'Iris Bloom',
    album: 'Bloom',
    duration: '2:44',
    color: Color(0xFF5C3A3A),
  ),
  MockTrack(
    id: 't12',
    title: 'The Last Train',
    artist: 'Kite Season',
    album: 'Nightdrive',
    duration: '5:11',
    color: Color(0xFF315C4A),
  ),
];

final List<MockCollection> mockCollections = <MockCollection>[
  MockCollection(
    id: 'c1',
    title: 'Late Night Drive',
    subtitle: 'Nova Lane',
    kind: MockKind.playlist,
    color: Color(0xFF533B6B),
    icon: Icons.nightlight_outlined,
    tracks: <MockTrack>[
      mockTracks[0],
      mockTracks[3],
      mockTracks[9],
      mockTracks[6],
    ],
  ),
  MockCollection(
    id: 'c2',
    title: 'Open Skies',
    subtitle: 'The Wandering Hours',
    kind: MockKind.album,
    color: Color(0xFF2D4B63),
    icon: Icons.album,
    tracks: <MockTrack>[mockTracks[1], mockTracks[8], mockTracks[4]],
  ),
  MockCollection(
    id: 'c3',
    title: 'Bloom',
    subtitle: 'Iris Bloom',
    kind: MockKind.album,
    color: Color(0xFF5C3A3A),
    icon: Icons.album,
    tracks: <MockTrack>[mockTracks[2], mockTracks[10], mockTracks[5]],
  ),
  MockCollection(
    id: 'c4',
    title: 'Nightdrive',
    subtitle: 'Kite Season',
    kind: MockKind.album,
    color: Color(0xFF315C4A),
    icon: Icons.album,
    tracks: <MockTrack>[mockTracks[3], mockTracks[11], mockTracks[0]],
  ),
  MockCollection(
    id: 'c5',
    title: 'Long Way Round',
    subtitle: 'June & The Pines',
    kind: MockKind.album,
    color: Color(0xFF5A5230),
    icon: Icons.album,
    tracks: <MockTrack>[mockTracks[4], mockTracks[7], mockTracks[1]],
  ),
  MockCollection(
    id: 'c6',
    title: 'Quiet Places',
    subtitle: 'Sora',
    kind: MockKind.album,
    color: Color(0xFF3A3A5C),
    icon: Icons.album,
    tracks: <MockTrack>[mockTracks[5], mockTracks[2], mockTracks[10]],
  ),
  MockCollection(
    id: 'c7',
    title: 'Velvet Static',
    subtitle: '艺术家',
    kind: MockKind.artist,
    color: Color(0xFF60405A),
    icon: Icons.person,
    tracks: <MockTrack>[mockTracks[6], mockTracks[0], mockTracks[3]],
  ),
  MockCollection(
    id: 'c8',
    title: 'Marlow',
    subtitle: '艺术家',
    kind: MockKind.artist,
    color: Color(0xFF2F5555),
    icon: Icons.person,
    tracks: <MockTrack>[mockTracks[7], mockTracks[4], mockTracks[9]],
  ),
  MockCollection(
    id: 'c9',
    title: 'Nova Lane',
    subtitle: '艺术家',
    kind: MockKind.artist,
    color: Color(0xFF533B6B),
    icon: Icons.person,
    tracks: <MockTrack>[mockTracks[0], mockTracks[9], mockTracks[6]],
  ),
  MockCollection(
    id: 'c10',
    title: 'Iris Bloom',
    subtitle: '艺术家',
    kind: MockKind.artist,
    color: Color(0xFF5C3A3A),
    icon: Icons.person,
    tracks: <MockTrack>[mockTracks[2], mockTracks[10], mockTracks[5]],
  ),
  MockCollection(
    id: 'c11',
    title: 'Daily Mix 1',
    subtitle: 'Nova Lane、Sora、Kite Season',
    kind: MockKind.playlist,
    color: Color(0xFF2D4B63),
    icon: Icons.auto_awesome,
    tracks: <MockTrack>[
      mockTracks[0],
      mockTracks[5],
      mockTracks[3],
      mockTracks[9],
    ],
  ),
  MockCollection(
    id: 'c12',
    title: 'Discover Weekly',
    subtitle: '每周为你更新',
    kind: MockKind.playlist,
    color: Color(0xFF315C4A),
    icon: Icons.explore_outlined,
    tracks: <MockTrack>[
      mockTracks[1],
      mockTracks[4],
      mockTracks[7],
      mockTracks[11],
    ],
  ),
  MockCollection(
    id: 'c13',
    title: 'Chill Hits',
    subtitle: '放松一下',
    kind: MockKind.playlist,
    color: Color(0xFF3A3A5C),
    icon: Icons.spa_outlined,
    tracks: <MockTrack>[mockTracks[2], mockTracks[5], mockTracks[8]],
  ),
  MockCollection(
    id: 'c14',
    title: 'New Releases',
    subtitle: '本周新发行',
    kind: MockKind.playlist,
    color: Color(0xFF60405A),
    icon: Icons.new_releases_outlined,
    tracks: <MockTrack>[mockTracks[6], mockTracks[10], mockTracks[1]],
  ),
];

final List<MockShelf> mockShelves = <MockShelf>[
  MockShelf(
    title: '最近播放',
    items: <MockCollection>[
      mockCollections[0],
      mockCollections[1],
      mockCollections[3],
      mockCollections[5],
      mockCollections[6],
      mockCollections[8],
    ],
  ),
  MockShelf(
    title: '为你打造',
    items: <MockCollection>[
      mockCollections[10],
      mockCollections[11],
      mockCollections[12],
      mockCollections[13],
      mockCollections[5],
      mockCollections[2],
      mockCollections[0],
    ],
  ),
  MockShelf(
    title: '推荐歌单',
    items: <MockCollection>[
      mockCollections[12],
      mockCollections[0],
      mockCollections[11],
      mockCollections[10],
      mockCollections[13],
      mockCollections[3],
    ],
  ),
  MockShelf(
    title: '热门专辑',
    items: <MockCollection>[
      mockCollections[1],
      mockCollections[2],
      mockCollections[4],
      mockCollections[5],
      mockCollections[3],
    ],
  ),
  MockShelf(
    title: '流行艺术家',
    items: <MockCollection>[
      mockCollections[6],
      mockCollections[8],
      mockCollections[7],
      mockCollections[9],
      mockCollections[6],
      mockCollections[8],
    ],
  ),
  MockShelf(
    title: '新发行',
    items: <MockCollection>[
      mockCollections[13],
      mockCollections[4],
      mockCollections[2],
      mockCollections[1],
      mockCollections[0],
    ],
  ),
];

const List<String> mockHomeChips = <String>[
  'All',
  '为你推荐',
  '最近播放',
  '新发行',
  '流行',
  '摇滚',
  '放松',
  '睡前',
  '通勤',
  '派对',
];

final List<MockCollection> mockLibrary = <MockCollection>[
  mockCollections[0],
  mockCollections[10],
  mockCollections[1],
  mockCollections[6],
  mockCollections[11],
  mockCollections[2],
  mockCollections[8],
  mockCollections[3],
  mockCollections[5],
  mockCollections[7],
  mockCollections[4],
  mockCollections[9],
];

const List<String> mockGenres = <String>[
  '流行',
  '嘻哈',
  '摇滚',
  '拉丁',
  '电子',
  'R&B',
  '独立',
  '影视',
  '爵士',
  '古典',
  '民谣',
  '游戏',
  '运动',
  '旅行',
  '学习',
  '睡眠',
];
