import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/playback_session_tracker.dart';

void main() {
  test('网易云播放达到阈值后记录平台曲目 ID', () {
    PlaySessionEvent? recorded;
    final tracker = PlaybackSessionTracker(
      sourceId: () => 'local-library',
      queueSource: () => '网易云最近播放',
      onEvent: (event) => recorded = event,
    );

    tracker.onTrackChanged(
      rust.UiTrack(
        id: 'netease:123456',
        title: 'Test Song',
        artist: 'Test Artist',
        album: 'Test Album',
        albumArtist: 'Test Artist',
        albumId: '',
        artistId: '',
        duration: '3:00',
        durationSeconds: BigInt.from(180),
        path: '',
        source: 'netease',
        sourceId: 'musicapi:http://127.0.0.1:8080',
      ),
    );
    tracker.onPlaying(true);
    tracker.setNeteaseScrobbleEligible(true);
    tracker.setPlaybackOrigin('netease_native');
    for (var second = 1; second <= 30; second++) {
      tracker.onPosition(Duration(seconds: second));
    }
    tracker.onCompleted();

    expect(recorded, isNotNull);
    expect(recorded!.source, 'netease');
    expect(recorded!.sourceId, 'musicapi:http://127.0.0.1:8080');
    expect(recorded!.trackId, '123456');
    expect(recorded!.listenedMs, 30000);
    expect(recorded!.neteaseScrobbleEligible, isTrue);
    expect(recorded!.playbackOrigin, 'netease_native');
  });

  test('QQ 在线曲目使用独立 source 记录', () {
    PlaySessionEvent? recorded;
    final tracker = PlaybackSessionTracker(
      sourceId: () => 'local-library',
      queueSource: () => 'QQ 音乐',
      onEvent: (event) => recorded = event,
    );

    tracker.onTrackChanged(
      rust.UiTrack(
        id: 'qq:002PZvTU4YHsBI',
        title: 'QQ Song',
        artist: 'Artist',
        album: 'Album',
        albumArtist: 'Artist',
        albumId: '',
        artistId: '',
        duration: '3:00',
        durationSeconds: BigInt.from(180),
        path: '',
        source: 'qq',
        sourceId: 'musicapi:http://127.0.0.1:8080',
      ),
    );
    tracker.onPlaying(true);
    for (var second = 1; second <= 30; second++) {
      tracker.onPosition(Duration(seconds: second));
    }
    tracker.onCompleted();

    expect(recorded, isNotNull);
    expect(recorded!.source, 'qq');
    expect(recorded!.sourceId, 'musicapi:http://127.0.0.1:8080');
    expect(recorded!.trackId, '002PZvTU4YHsBI');
  });

  test('fallback 播放的网易云曲目不允许提交', () {
    PlaySessionEvent? recorded;
    final tracker = PlaybackSessionTracker(
      sourceId: () => 'local-library',
      queueSource: () => '网易云最近播放',
      onEvent: (event) => recorded = event,
    );

    tracker.onTrackChanged(
      rust.UiTrack(
        id: 'netease:123456',
        title: 'Test Song',
        artist: 'Test Artist',
        album: 'Test Album',
        albumArtist: 'Test Artist',
        albumId: '',
        artistId: '',
        duration: '3:00',
        durationSeconds: BigInt.from(180),
        path: '',
        source: 'netease',
        sourceId: 'musicapi:http://127.0.0.1:8080',
      ),
    );
    tracker.onPlaying(true);
    tracker.setPlaybackOrigin('netease_lx_fallback');
    for (var second = 1; second <= 30; second++) {
      tracker.onPosition(Duration(seconds: second));
    }
    tracker.onCompleted();

    expect(recorded, isNotNull);
    expect(recorded!.source, 'netease');
    expect(recorded!.neteaseScrobbleEligible, isFalse);
    expect(recorded!.playbackOrigin, 'netease_lx_fallback');
  });
}
