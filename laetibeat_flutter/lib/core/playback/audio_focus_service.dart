import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/player/playback_backend.dart';
import '../../widgets/player/player_provider.dart';
import 'audio_interruption_resume_intent.dart';

/// 音频焦点补偿服务。
///
/// 系统媒体会话由 `audio_service` 独占（mpv 后端不调用
/// `Player.setMediaSession`），引擎侧由本服务接管焦点：
///
/// - `configure(music)`：标准的音乐播放音频会话；
/// - 打断（电话、其他应用）开始 → 暂停，并记录是否应该在结束后恢复；
/// - 打断结束 → 只在“因打断而暂停”时恢复；
/// - 拔耳机 → 暂停，不自动恢复；
/// - 进入播放态 → `setActive(true)`，Android 侧才会注册焦点监听。
class AudioFocusService {
  AudioFocusService({required this._container, required this._backend});

  final ProviderContainer _container;
  final PlaybackBackend _backend;
  final AudioInterruptionResumeIntent _intent = AudioInterruptionResumeIntent();

  ProviderSubscription<PlayerState>? _playerSubscription;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSubscription;
  StreamSubscription<void>? _noisySubscription;
  StreamSubscription<void>? _userPauseSubscription;

  bool _configured = false;
  bool _wasPlaying = false;

  /// 诊断用：最近一次 `setActive(true)` 是否成功（null = 还没申请过）。
  bool? get lastActivateOk => _lastActivateOk;
  bool? _lastActivateOk;

  /// 诊断用：申请焦点的次数。
  int get activateCount => _activateCount;
  int _activateCount = 0;

  Future<void> initialize() async {
    if (_configured) return;
    _configured = true;

    // 先挂状态监听，保证 configure 完成前的播放态变化也能申请焦点。
    _playerSubscription = _container.listen<PlayerState>(
      playerProvider,
      (PlayerState? previous, PlayerState next) => _onPlayerStateChanged(next),
      fireImmediately: true,
    );

    // 用户主动暂停与系统打断是两件事：只有前者会取消“结束后自动恢复”。
    if (_backend case final UserPauseSource source) {
      _userPauseSubscription = source.userPauseRequests.listen((_) {
        _intent.userRequestedPause();
      });
    }

    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _interruptionSubscription = session.interruptionEventStream.listen(
        _onInterruption,
      );
      _noisySubscription = session.becomingNoisyEventStream.listen((_) {
        debugPrint('[AudioFocusService] 拔出耳机，暂停播放');
        _intent.userRequestedPause();
        unawaited(_pause());
      });
    } catch (error) {
      // 焦点补偿缺席只让打断场景退化为“不停播”，不影响播放本身。
      debugPrint('[AudioFocusService] 音频会话初始化失败: $error');
    }
  }

  void _onPlayerStateChanged(PlayerState state) {
    final playing = state.isPlaying;
    if (playing && !_wasPlaying) {
      _intent.userRequestedPlay();
      unawaited(_activate());
    }
    _wasPlaying = playing;
  }

  void _onInterruption(AudioInterruptionEvent event) {
    if (event.type == AudioInterruptionType.duck) {
      unawaited(_applyDuck(event.begin ? 0.2 : 1.0));
      return;
    }

    if (event.type == AudioInterruptionType.unknown) {
      if (event.begin) {
        _intent.cancel();
        unawaited(_pause());
      }
      return;
    }

    if (event.type != AudioInterruptionType.pause) return;

    if (event.begin) {
      final wasPlaying = _container.read(playerProvider).isPlaying;
      _intent.interruptionBegan(wasPlaying: wasPlaying);
      if (wasPlaying) {
        unawaited(_pause());
      }
      return;
    }

    if (_intent.interruptionEnded()) {
      debugPrint('[AudioFocusService] 打断结束，恢复播放');
      unawaited(_resume());
    }
  }

  Future<void> _pause() async {
    await _container.read(playerProvider.notifier).pause();
  }

  Future<void> _resume() async {
    await _container.read(playerProvider.notifier).resume();
  }

  Future<void> _applyDuck(double factor) async {
    if (_backend case final AudioDuckController duck) {
      try {
        await duck.setDuckFactor(factor);
      } catch (error) {
        debugPrint('[AudioFocusService] 调整 duck 音量失败: $error');
      }
    }
  }

  /// 申请音频焦点。Android 侧 `setActive(true)` 即 requestAudioFocus。
  Future<void> _activate() async {
    _activateCount++;
    try {
      final session = await AudioSession.instance;
      await session.setActive(true);
      _lastActivateOk = true;
    } catch (error) {
      _lastActivateOk = false;
      debugPrint('[AudioFocusService] 申请音频焦点失败: $error');
    }
  }

  Future<void> dispose() async {
    _playerSubscription?.close();
    await _interruptionSubscription?.cancel();
    await _noisySubscription?.cancel();
    await _userPauseSubscription?.cancel();
    _playerSubscription = null;
    _interruptionSubscription = null;
    _noisySubscription = null;
    _userPauseSubscription = null;
  }
}
