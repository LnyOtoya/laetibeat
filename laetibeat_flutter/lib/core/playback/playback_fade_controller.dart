import 'dart:async';
import 'dart:math' as math;

class PlaybackFadeController {
  PlaybackFadeController(this._setBackendVolume);

  static const Duration _stepInterval = Duration(milliseconds: 40);

  final Future<void> Function(double volume) _setBackendVolume;
  Future<void> _volumeWriteTail = Future<void>.value();
  int _generation = 0;
  double _volume = 1;

  double get volume => _volume;

  void cancel() {
    _generation++;
  }

  Future<void> setVolume(double volume) async {
    cancel();
    _volume = volume.clamp(0.0, 1.0).toDouble();
    await _writeVolume(_volume);
  }

  Future<void> flush() => _volumeWriteTail;

  Future<bool> fadeTo(double target, double seconds) async {
    cancel();
    final generation = _generation;
    final boundedTarget = target.clamp(0.0, 1.0).toDouble();
    final durationMs = math.max(0, (seconds * 1000).round()).toInt();
    final start = _volume;

    if (durationMs == 0 || (start - boundedTarget).abs() < 0.001) {
      _volume = boundedTarget;
      await _writeVolume(boundedTarget);
      return generation == _generation;
    }

    final steps = (durationMs / _stepInterval.inMilliseconds)
        .ceil()
        .clamp(1, 250)
        .toInt();
    final stopwatch = Stopwatch()..start();

    for (var step = 1; step <= steps; step++) {
      final elapsedTarget = Duration(
        milliseconds: (durationMs * step / steps).round(),
      );
      final delay = elapsedTarget - stopwatch.elapsed;
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      if (generation != _generation) return false;

      final progress = step / steps;
      final curvedProgress = boundedTarget > start
          ? progress * progress
          : progress;
      _volume = start + (boundedTarget - start) * curvedProgress;
      await _writeVolume(_volume);
      if (generation != _generation) return false;
    }

    _volume = boundedTarget;
    return true;
  }

  Future<void> _writeVolume(double volume) {
    final operation = _volumeWriteTail.then<void>(
      (_) => _setBackendVolume(volume),
    );
    _volumeWriteTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }
}
