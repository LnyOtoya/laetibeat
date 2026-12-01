import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/playback/playback_fade_controller.dart';

void main() {
  group('PlaybackFadeController', () {
    test(
      'cancel completes the active fade and prevents stale volume writes',
      () async {
        final volumes = <double>[];
        final controller = PlaybackFadeController((volume) async {
          volumes.add(volume);
        });

        final fade = controller.fadeTo(0, 0.2);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        controller.cancel();

        expect(await fade, isFalse);
        expect(volumes, isEmpty);
      },
    );

    test(
      'a newer fade supersedes an older fade and reaches its target',
      () async {
        final volumes = <double>[];
        final controller = PlaybackFadeController((volume) async {
          volumes.add(volume);
        });

        final oldFade = controller.fadeTo(0, 0.2);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        final newFade = controller.fadeTo(1, 0.04);

        expect(await oldFade, isFalse);
        expect(await newFade, isTrue);
        expect(controller.volume, 1);
        expect(volumes.last, 1);
      },
    );

    test('fade-in starts more gently than a linear volume ramp', () async {
      final volumes = <double>[];
      final controller = PlaybackFadeController((volume) async {
        volumes.add(volume);
      });

      await controller.setVolume(0);
      volumes.clear();
      await controller.fadeTo(1, 0.2);

      expect(volumes.first, closeTo(0.04, 0.01));
      expect(volumes.last, 1);
    });

    test(
      'volume writes are serialized when the backend is slower than a step',
      () async {
        var activeWrites = 0;
        var maxActiveWrites = 0;
        final controller = PlaybackFadeController((_) async {
          activeWrites++;
          maxActiveWrites = activeWrites > maxActiveWrites
              ? activeWrites
              : maxActiveWrites;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          activeWrites--;
        });

        expect(await controller.fadeTo(0, 0.08), isTrue);
        expect(maxActiveWrites, 1);
      },
    );
  });
}
