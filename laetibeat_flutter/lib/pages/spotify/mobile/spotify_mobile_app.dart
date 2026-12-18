import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/skin/app_skin.dart';
import '../../../app/skin/app_skin_provider.dart';
import '../../../skins/spotify/design/tokens/spotify_tokens.dart';

/// Spotify 移动端入口占位页面。
///
/// TODO: 接入真实的 Spotify 移动端壳与页面。
class SpotifyMobileApp extends ConsumerWidget {
  const SpotifyMobileApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: SpotifyTokens.backgroundBase,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.music_note,
                    color: SpotifyTokens.green,
                    size: 64,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Spotify 移动端',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '页面占位，后续将接入真实的 Spotify 移动端界面。',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => ref
                        .read(appSkinProvider.notifier)
                        .setSkin(AppSkinId.expressive),
                    child: const Text('切换到 Material 3 Expressive'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
