import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../widgets/online_cover.dart';
import '../spotify_tokens.dart';

/// 桌面 Spotify 皮肤的封面组件。
///
/// 走现有在线图片代理，但占位和圆角使用 Spotify token，不读取 M3 主题。
class SpotifyCover extends ConsumerWidget {
  const SpotifyCover({
    super.key,
    required this.url,
    required this.size,
    this.borderRadius = SpotifyTokens.radiusLargerAll,
  });

  final String? url;
  final double size;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = url?.trim() ?? '';
    final proxyUrl = value.isEmpty ? null : onlineImageProxyUrl(ref, value);
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox.square(
        dimension: size,
        child: proxyUrl == null
            ? const ColoredBox(
                color: SpotifyTokens.backgroundHighlight,
                child: Icon(
                  Icons.music_note,
                  color: SpotifyTokens.essentialSubdued,
                ),
              )
            : Image.network(
                proxyUrl,
                headers: onlineImageRequestHeaders(ref),
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: SpotifyTokens.backgroundHighlight,
                  child: Icon(
                    Icons.music_note,
                    color: SpotifyTokens.essentialSubdued,
                  ),
                ),
              ),
      ),
    );
  }
}
