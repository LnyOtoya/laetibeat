import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'persistence.dart' show sharedPreferencesProvider;

const String kSpotifyShortcutsKey = 'spotify.shortcuts';

enum SpotifyShortcutAction {
  togglePlay('播放 / 暂停'),
  previous('上一首'),
  next('下一首'),
  shuffle('随机播放'),
  repeat('循环模式'),
  queue('打开队列'),
  fullscreen('全屏播放'),
  mute('静音 / 取消静音'),
  focusSearch('搜索'),
  explore('Explore'),
  settings('设置'),
  lyrics('显示歌词'),
  back('后退'),
  forward('前进'),
  home('主页'),
  liked('我喜欢的音乐'),
  likeCurrent('喜欢当前歌曲'),
  toggleLeftSidebar('折叠 / 展开音乐库'),
  toggleRightPanel('显示 / 隐藏右侧面板'),
  seekForward('快进 10 秒'),
  seekBack('快退 10 秒'),
  help('显示快捷键帮助');

  const SpotifyShortcutAction(this.label);

  final String label;
}

class SpotifyKeyCombo {
  const SpotifyKeyCombo({
    required this.key,
    this.ctrl = false,
    this.shift = false,
    this.alt = false,
  });

  final LogicalKeyboardKey key;
  final bool ctrl;
  final bool shift;
  final bool alt;

  String toToken() =>
      '${ctrl ? 1 : 0}${shift ? 1 : 0}${alt ? 1 : 0}:${key.keyId}';

  static SpotifyKeyCombo? fromToken(String? token) {
    if (token == null || token.isEmpty) return null;
    final parts = token.split(':');
    if (parts.length != 2) return null;
    final flags = parts[0];
    if (flags.length != 3) return null;
    final keyId = int.tryParse(parts[1]);
    if (keyId == null) return null;
    final key = LogicalKeyboardKey.findKeyByKeyId(keyId);
    if (key == null) return null;
    return SpotifyKeyCombo(
      key: key,
      ctrl: flags[0] == '1',
      shift: flags[1] == '1',
      alt: flags[2] == '1',
    );
  }

  bool matches(SpotifyKeyCombo other) =>
      key == other.key &&
      ctrl == other.ctrl &&
      shift == other.shift &&
      alt == other.alt;

  List<String> get labels => <String>[
    if (ctrl) 'Ctrl',
    if (shift) 'Shift',
    if (alt) 'Alt',
    _keyLabel(key),
  ];

  static String _keyLabel(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.space) return 'Space';
    if (key == LogicalKeyboardKey.arrowLeft) return '←';
    if (key == LogicalKeyboardKey.arrowRight) return '→';
    if (key == LogicalKeyboardKey.arrowUp) return '↑';
    if (key == LogicalKeyboardKey.arrowDown) return '↓';
    if (key == LogicalKeyboardKey.comma) return ',';
    if (key == LogicalKeyboardKey.period) return '.';
    if (key == LogicalKeyboardKey.slash) return '/';
    if (key == LogicalKeyboardKey.bracketLeft) return '[';
    if (key == LogicalKeyboardKey.bracketRight) return ']';
    if (key == LogicalKeyboardKey.escape) return 'Esc';
    if (key == LogicalKeyboardKey.enter) return 'Enter';
    final label = key.keyLabel.trim();
    if (label.isNotEmpty) return label.toUpperCase();
    return key.debugName ?? 'Key';
  }
}

class SpotifyShortcutsDefaults {
  const SpotifyShortcutsDefaults._();

  static const Map<SpotifyShortcutAction, SpotifyKeyCombo>
  combos = <SpotifyShortcutAction, SpotifyKeyCombo>{
    SpotifyShortcutAction.togglePlay: SpotifyKeyCombo(
      key: LogicalKeyboardKey.space,
    ),
    SpotifyShortcutAction.previous: SpotifyKeyCombo(
      key: LogicalKeyboardKey.arrowLeft,
      ctrl: true,
    ),
    SpotifyShortcutAction.next: SpotifyKeyCombo(
      key: LogicalKeyboardKey.arrowRight,
      ctrl: true,
    ),
    SpotifyShortcutAction.shuffle: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyS,
    ),
    SpotifyShortcutAction.repeat: SpotifyKeyCombo(key: LogicalKeyboardKey.keyR),
    SpotifyShortcutAction.queue: SpotifyKeyCombo(key: LogicalKeyboardKey.keyQ),
    SpotifyShortcutAction.fullscreen: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyF,
    ),
    SpotifyShortcutAction.mute: SpotifyKeyCombo(key: LogicalKeyboardKey.keyM),
    SpotifyShortcutAction.focusSearch: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyK,
      ctrl: true,
    ),
    SpotifyShortcutAction.explore: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyE,
      ctrl: true,
    ),
    SpotifyShortcutAction.settings: SpotifyKeyCombo(
      key: LogicalKeyboardKey.comma,
      ctrl: true,
    ),
    SpotifyShortcutAction.lyrics: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyL,
      ctrl: true,
      shift: true,
    ),
    SpotifyShortcutAction.back: SpotifyKeyCombo(
      key: LogicalKeyboardKey.bracketLeft,
      ctrl: true,
    ),
    SpotifyShortcutAction.forward: SpotifyKeyCombo(
      key: LogicalKeyboardKey.bracketRight,
      ctrl: true,
    ),
    SpotifyShortcutAction.home: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyH,
      alt: true,
      shift: true,
    ),
    SpotifyShortcutAction.liked: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyS,
      alt: true,
      shift: true,
    ),
    SpotifyShortcutAction.likeCurrent: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyB,
      alt: true,
      shift: true,
    ),
    SpotifyShortcutAction.toggleLeftSidebar: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyL,
      alt: true,
      shift: true,
    ),
    SpotifyShortcutAction.toggleRightPanel: SpotifyKeyCombo(
      key: LogicalKeyboardKey.keyR,
      alt: true,
      shift: true,
    ),
    SpotifyShortcutAction.seekForward: SpotifyKeyCombo(
      key: LogicalKeyboardKey.arrowRight,
      shift: true,
    ),
    SpotifyShortcutAction.seekBack: SpotifyKeyCombo(
      key: LogicalKeyboardKey.arrowLeft,
      shift: true,
    ),
    SpotifyShortcutAction.help: SpotifyKeyCombo(
      key: LogicalKeyboardKey.slash,
      shift: true,
    ),
  };
}

class SpotifyShortcutsNotifier
    extends Notifier<Map<SpotifyShortcutAction, SpotifyKeyCombo>> {
  @override
  Map<SpotifyShortcutAction, SpotifyKeyCombo> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(kSpotifyShortcutsKey);
    final stored = <String, String>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            stored[entry.key.toString()] = entry.value.toString();
          }
        }
      } catch (_) {
        // Ignore corrupt preferences and fall back to defaults.
      }
    }
    final result = <SpotifyShortcutAction, SpotifyKeyCombo>{
      ...SpotifyShortcutsDefaults.combos,
    };
    for (final action in SpotifyShortcutAction.values) {
      final parsed = SpotifyKeyCombo.fromToken(stored[action.name]);
      if (parsed != null) result[action] = parsed;
    }
    return Map<SpotifyShortcutAction, SpotifyKeyCombo>.unmodifiable(result);
  }

  void setCombo(SpotifyShortcutAction action, SpotifyKeyCombo combo) {
    final next = <SpotifyShortcutAction, SpotifyKeyCombo>{...state};
    final previous = next[action];
    final conflicts = next.entries
        .where((entry) => entry.key != action && entry.value.matches(combo))
        .toList(growable: false);
    if (previous != null && conflicts.isNotEmpty) {
      next[conflicts.first.key] = previous;
    }
    next[action] = combo;
    state = Map<SpotifyShortcutAction, SpotifyKeyCombo>.unmodifiable(next);
    _persist(next);
  }

  void reset() {
    state = Map<SpotifyShortcutAction, SpotifyKeyCombo>.unmodifiable(
      SpotifyShortcutsDefaults.combos,
    );
    unawaited(ref.read(sharedPreferencesProvider).remove(kSpotifyShortcutsKey));
  }

  void _persist(Map<SpotifyShortcutAction, SpotifyKeyCombo> map) {
    final encoded = <String, String>{
      for (final entry in map.entries) entry.key.name: entry.value.toToken(),
    };
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setString(kSpotifyShortcutsKey, jsonEncode(encoded)),
    );
  }
}

final spotifyShortcutsProvider =
    NotifierProvider<
      SpotifyShortcutsNotifier,
      Map<SpotifyShortcutAction, SpotifyKeyCombo>
    >(SpotifyShortcutsNotifier.new);
