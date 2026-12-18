import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/online/online_provider.dart';
import 'mock_data.dart';

const List<Color> _realPalette = <Color>[
  Color(0xFF533B6B),
  Color(0xFF2D4B63),
  Color(0xFF5C3A3A),
  Color(0xFF315C4A),
  Color(0xFF5A5230),
  Color(0xFF3A3A5C),
  Color(0xFF60405A),
  Color(0xFF2F5555),
];

Color mockColorForId(String id) {
  if (id.isEmpty) return _realPalette.first;
  var hash = 0;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return _realPalette[hash % _realPalette.length];
}

const MockTrack mockPlaceholderTrack = MockTrack(
  id: '__empty__',
  title: '尚未播放音乐',
  artist: '',
  album: '',
  duration: '0:00',
  color: Color(0xFF2A2A2A),
);

MockTrack mockTrackFromReal(rust.UiTrack track, {bool liked = false}) {
  return MockTrack(
    id: track.id,
    title: track.title,
    artist: track.artist,
    album: track.album,
    duration: track.duration,
    color: mockColorForId(track.id),
    liked: liked,
    coverUrl: track.coverId,
    realTrack: track,
  );
}

MockCollection realPlaylistCollection(
  rust_online.UiOnlinePlaylist playlist, {
  String? title,
  String? subtitle,
  MockKind kind = MockKind.playlist,
  IconData icon = Icons.queue_music,
  bool ownedByViewer = false,
}) {
  final creator = playlist.creator?.trim() ?? '';
  return MockCollection(
    id: playlist.id,
    title: title ?? playlist.name,
    subtitle: subtitle ?? (creator.isEmpty ? '播放列表' : creator),
    kind: kind,
    color: mockColorForId(playlist.id),
    icon: icon,
    tracks: const <MockTrack>[],
    coverUrl: playlist.coverUrl,
    onlineSource: playlist.source,
    ownedByViewer: ownedByViewer,
    description: playlist.description,
  );
}

MockCollection realAlbumCollection(rust_online.UiOnlineAlbum album) {
  return MockCollection(
    id: album.id,
    title: album.name,
    subtitle: album.artist ?? '专辑',
    kind: MockKind.album,
    color: mockColorForId(album.id),
    icon: Icons.album,
    tracks: const <MockTrack>[],
    coverUrl: album.coverUrl,
    onlineSource: album.source,
  );
}

MockCollection realArtistAlbumCollection(
  OnlineArtistAlbum album, {
  required String artistName,
}) {
  return MockCollection(
    id: album.id,
    title: album.name,
    subtitle: artistName.isEmpty ? '专辑' : artistName,
    kind: MockKind.album,
    color: mockColorForId(album.id),
    icon: Icons.album,
    tracks: const <MockTrack>[],
    coverUrl: album.coverUrl,
    onlineSource: 'netease',
  );
}

MockCollection realArtistCollection(OnlineArtist artist) {
  return MockCollection(
    id: artist.id,
    title: artist.name,
    subtitle: '艺术家',
    kind: MockKind.artist,
    color: mockColorForId(artist.id),
    icon: Icons.person,
    tracks: const <MockTrack>[],
    coverUrl: artist.coverUrl,
    onlineSource: 'netease',
  );
}

MockCollection realHomeItemCollection(rust_online.UiOnlineHomeItem item) {
  final isAlbum = item.kind == 'album' || item.kind == 'digitalAlbum';
  return MockCollection(
    id: item.id,
    title: item.title,
    subtitle: item.subtitle.trim().isEmpty ? item.artists : item.subtitle,
    kind: isAlbum ? MockKind.album : MockKind.playlist,
    color: mockColorForId(item.id),
    icon: isAlbum ? Icons.album : Icons.queue_music,
    tracks: const <MockTrack>[],
    coverUrl: item.coverUrl,
    onlineSource: item.source,
  );
}

MockCollection realTrackCollection(rust.UiTrack track) {
  return MockCollection(
    id: 'track-${track.id}',
    title: track.title,
    subtitle: track.artist,
    kind: MockKind.playlist,
    color: mockColorForId(track.id),
    icon: Icons.music_note,
    tracks: <MockTrack>[mockTrackFromReal(track)],
    coverUrl: track.coverId,
  );
}

MockCollection realCollectionWithTracks(
  MockCollection collection,
  List<rust.UiTrack> tracks, {
  Set<String> likedIds = const <String>{},
}) {
  return collection.withTracks(
    tracks
        .map(
          (track) =>
              mockTrackFromReal(track, liked: likedIds.contains(track.id)),
        )
        .toList(growable: false),
  );
}

List<rust.UiTrack> realTracksOf(MockCollection collection) {
  return collection.tracks
      .map((track) => track.realTrack)
      .whereType<rust.UiTrack>()
      .toList(growable: false);
}
