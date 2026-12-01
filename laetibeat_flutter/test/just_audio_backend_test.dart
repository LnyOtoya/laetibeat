import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/playback/just_audio_backend.dart';

void main() {
  test(
    'play command returns before the track playback future completes',
    () async {
      final playback = Completer<void>();
      var started = false;

      await JustAudioBackend.launchJustAudioPlayback(() {
        started = true;
        return playback.future;
      }, onError: (error) => fail('$error'));

      expect(started, isTrue);
      expect(playback.isCompleted, isFalse);
      playback.complete();
    },
  );
}
