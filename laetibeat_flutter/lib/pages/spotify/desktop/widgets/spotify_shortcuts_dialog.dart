import 'package:material_ui/material_ui.dart';

import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

Future<void> showSpotifyShortcutsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) {
      return Dialog(
        backgroundColor: SpotifyTokens.backgroundElevatedBase,
        shape: const RoundedRectangleBorder(
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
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
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close),
                      color: SpotifyTokens.textSubdued,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: <Widget>[
                        _ShortcutRow(label: '播放 / 暂停', keys: <String>['Space']),
                        _ShortcutRow(label: '上一首', keys: <String>['Ctrl', '←']),
                        _ShortcutRow(label: '下一首', keys: <String>['Ctrl', '→']),
                        _ShortcutRow(label: '随机播放', keys: <String>['S']),
                        _ShortcutRow(label: '循环模式', keys: <String>['R']),
                        _ShortcutRow(label: '打开队列', keys: <String>['Q']),
                        _ShortcutRow(label: '全屏播放', keys: <String>['F']),
                        _ShortcutRow(label: '关闭右侧面板', keys: <String>['Esc']),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.label, required this.keys});

  final String label;
  final List<String> keys;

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
          for (final key in keys) ...<Widget>[
            _KeyCap(label: key),
            const SizedBox(width: 6),
          ],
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
