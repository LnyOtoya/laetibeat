class AudioInterruptionResumeIntent {
  bool _interruptionActive = false;
  bool _shouldResume = false;

  void interruptionBegan({required bool wasPlaying}) {
    if (_interruptionActive) return;
    _interruptionActive = true;
    _shouldResume = wasPlaying;
  }

  void userRequestedPlay() {
    if (_interruptionActive) _shouldResume = true;
  }

  void userRequestedPause() {
    _shouldResume = false;
  }

  void cancel() {
    _interruptionActive = false;
    _shouldResume = false;
  }

  bool interruptionEnded() {
    if (!_interruptionActive) return false;
    _interruptionActive = false;
    final shouldResume = _shouldResume;
    _shouldResume = false;
    return shouldResume;
  }
}
