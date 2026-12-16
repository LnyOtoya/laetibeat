import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/online/online_image.dart';
import '../../../../features/player/cover_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

/// 桌面 Spotify 皮肤的封面组件。
///
/// 支持三种来源：
/// - 在线 URL；
/// - 本地 / Subsonic 的 UiTrack（走 trackCoverProvider）；
/// - 远端专辑 / 艺术家 coverId（走 remoteCoverProvider）。
class SpotifyCover extends ConsumerWidget {
  const SpotifyCover({
    super.key,
    this.url,
    this.track,
    this.remoteSourceId,
    this.remoteCoverId,
    required this.size,
    this.borderRadius = SpotifyTokens.radiusLargerAll,
  });

  final String? url;
  final rust.UiTrack? track;
  final String? remoteSourceId;
  final String? remoteCoverId;
  final double size;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = _resolve(context, ref);
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox.square(dimension: size, child: child),
    );
  }

  Widget _resolve(BuildContext context, WidgetRef ref) {
    final localTrack = track;
    if (localTrack != null) {
      return ref
          .watch(trackCoverProvider(localTrack))
          .when(
            loading: () => _placeholder(),
            error: (_, _) => _placeholder(),
            data: (bytes) => _bytes(bytes),
          );
    }

    final sourceId = remoteSourceId;
    final coverId = remoteCoverId;
    if (sourceId != null && coverId != null && coverId.isNotEmpty) {
      return ref
          .watch(remoteCoverProvider((sourceId: sourceId, coverId: coverId)))
          .when(
            loading: () => _placeholder(),
            error: (_, _) => _placeholder(),
            data: (bytes) => _bytes(bytes),
          );
    }

    final imageConfig = ref.watch(onlineImageConfigProvider);
    final value = url?.trim() ?? '';
    if (value.isEmpty) return _placeholder();
    final proxyUrl = imageConfig.proxyUrl(value);
    if (proxyUrl == null) return _placeholder();
    return Image.network(
      proxyUrl,
      headers: imageConfig.headers,
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  Widget _bytes(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return _placeholder();
    return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
  }

  Widget _placeholder() {
    return const ColoredBox(
      color: SpotifyTokens.backgroundHighlight,
      child: Icon(Icons.music_note, color: SpotifyTokens.essentialSubdued),
    );
  }
}
