import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/playback/audio_interruption_resume_intent.dart';

void main() {
  test('manual pause during an interruption cancels automatic resume', () {
    final intent = AudioInterruptionResumeIntent();

    intent.interruptionBegan(wasPlaying: true);
    intent.userRequestedPause();

    expect(intent.interruptionEnded(), isFalse);
  });

  test('interruption resumes only when playback was intended', () {
    final intent = AudioInterruptionResumeIntent();

    intent.interruptionBegan(wasPlaying: true);
    expect(intent.interruptionEnded(), isTrue);
    expect(intent.interruptionEnded(), isFalse);
  });

  test('explicit play during an interruption preserves resume intent', () {
    final intent = AudioInterruptionResumeIntent();

    intent.interruptionBegan(wasPlaying: false);
    intent.userRequestedPlay();

    expect(intent.interruptionEnded(), isTrue);
  });

  test('cancel clears an interruption that should not auto-resume', () {
    final intent = AudioInterruptionResumeIntent();

    intent.interruptionBegan(wasPlaying: true);
    intent.cancel();

    expect(intent.interruptionEnded(), isFalse);
  });
}
