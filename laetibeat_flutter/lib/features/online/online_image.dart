import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../player/cover_color.dart';
import 'online_settings.dart';

/// 在线封面主色缓存；详情页和首页轮播共用。
final onlineCoverColorProvider = FutureProvider.family<Color?, String>((
  ref,
  url,
) async {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) return null;
  final token = await ref.watch(onlineTokenProvider.future);
  if (token == null || token.isEmpty) return null;
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        '$baseUrl/api/v1/image',
      ).replace(queryParameters: <String, String>{'url': trimmed}),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) return null;
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
    }
    if (bytes.isEmpty) return null;
    return await dominantCoverColor(Uint8List.fromList(bytes));
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
});

/// 网易云图片 CDN 会对 Dart 默认 HTTP 客户端返回 403。
/// 封面统一走本机 host 的 reqwest 图片代理，避免同一批图片部分失败。
String? onlineImageProxyUrl(WidgetRef ref, String url) {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  final token = ref.watch(onlineTokenProvider).value;
  if (baseUrl.isEmpty || token == null || token.isEmpty) return null;
  return '$baseUrl/api/v1/image?url=${Uri.encodeComponent(url)}';
}

Map<String, String> onlineImageRequestHeaders(WidgetRef ref) {
  final token = ref.watch(onlineTokenProvider).value;
  if (token == null || token.isEmpty) return const <String, String>{};
  return <String, String>{'Authorization': 'Bearer $token'};
}
