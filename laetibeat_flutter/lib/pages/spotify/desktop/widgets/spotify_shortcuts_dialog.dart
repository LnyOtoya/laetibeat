import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/settings/spotify_shortcuts_settings.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

Future<void> showSpotifyShortcutsDialog(
  BuildContext context, {
  bool editable = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) {
      return _SpotifyShortcutsDialog(editable: editable);
    },
  );
}

class _SpotifyShortcutsDialog extends ConsumerStatefulWidget {
  const _SpotifyShortcutsDialog({required this.editable});

  final bool editable;

  @override
  ConsumerState<_SpotifyShortcutsDialog> createState() =>
      _SpotifyShortcutsDialogState();
}

class _SpotifyShortcutsDialogState
    extends ConsumerState<_SpotifyShortcutsDialog> {
  final FocusNode _keyboardFocus = FocusNode(debugLabel: 'shortcut-recorder');
  SpotifyShortcutAction? _recording;

  @override
  void dispose() {
    _keyboardFocus.dispose();
    super.dispose();
  }

  void _startRecording(SpotifyShortcutAction action) {
    setState(() => _recording = action);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keyboardFocus.requestFocus();
    });
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final action = _recording;
    if (action == null || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      setState(() => _recording = null);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.control ||
        key == LogicalKeyboardKey.shift ||
        key == LogicalKeyboardKey.alt ||
        key == LogicalKeyboardKey.meta ||
        key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight) {
      return KeyEventResult.handled;
    }
    final combo = SpotifyKeyCombo(
      key: key,
      ctrl: HardwareKeyboard.instance.isControlPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
    );
    ref.read(spotifyShortcutsProvider.notifier).setCombo(action, combo);
    setState(() => _recording = null);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final combos = ref.watch(spotifyShortcutsProvider);
    return Focus(
      focusNode: _keyboardFocus,
      onKeyEvent: _onKeyEvent,
      child: Dialog(
        backgroundColor: SpotifyTokens.backgroundElevatedBase,
        shape: const RoundedRectangleBorder(
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 680),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '键盘快捷键',
                        style: TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (widget.editable && _recording == null)
                      TextButton(
                        onPressed: () =>
                            ref.read(spotifyShortcutsProvider.notifier).reset(),
                        style: TextButton.styleFrom(
                          foregroundColor: SpotifyTokens.textSubdued,
                        ),
                        child: const Text('恢复默认'),
                      ),
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close),
                      color: SpotifyTokens.textSubdued,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                if (widget.editable) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    _recording == null
                        ? '点击“更改”后按下新的按键组合，Esc 取消。'
                        : '正在为「${_recording!.label}」录制快捷键…按 Esc 取消',
                    style: const TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: <Widget>[
                        for (final action in SpotifyShortcutAction.values)
                          _ShortcutRow(
                            label: action.label,
                            combo:
                                combos[action] ??
                                SpotifyShortcutsDefaults.combos[action]!,
                            editable: widget.editable,
                            recording: _recording == action,
                            onEdit: _recording == null
                                ? () => _startRecording(action)
                                : null,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({
    required this.label,
    required this.combo,
    required this.editable,
    required this.recording,
    this.onEdit,
  });

  final String label;
  final SpotifyKeyCombo combo;
  final bool editable;
  final bool recording;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: SpotifyTokens.textSubdued,
                fontSize: 14,
              ),
            ),
          ),
          if (recording)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '请按新快捷键…',
                style: TextStyle(
                  color: SpotifyTokens.green,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            for (final key in combo.labels) ...<Widget>[
              _KeyCap(label: key),
              const SizedBox(width: 6),
            ],
          if (editable)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: TextButton(
                onPressed: onEdit,
                style: TextButton.styleFrom(
                  foregroundColor: SpotifyTokens.textBase,
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('更改'),
              ),
            ),
        ],
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 28),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: SpotifyTokens.backgroundHighlight,
        borderRadius: SpotifyTokens.radiusBaseAll,
        border: Border.all(color: SpotifyTokens.essentialSubdued),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: SpotifyTokens.textBase,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
