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

/// 在线图片代理所需的 baseUrl 与 token。
///
/// 业务层只负责计算，UI 直接 watch 这个配置并构造图片请求，避免业务模块
/// 反向依赖 WidgetRef。
class OnlineImageConfig {
  const OnlineImageConfig({required this.baseUrl, required this.token});

  final String baseUrl;
  final String? token;

  /// 网易云图片 CDN 会对 Dart 默认 HTTP 客户端返回 403。
  /// 封面统一走本机 host 的 reqwest 图片代理，避免同一批图片部分失败。
  String? proxyUrl(String url) {
    final currentToken = token;
    if (baseUrl.isEmpty || currentToken == null || currentToken.isEmpty) {
      return null;
    }
    return '$baseUrl/api/v1/image?url=${Uri.encodeComponent(url)}';
  }

  Map<String, String> get headers {
    final currentToken = token;
    if (currentToken == null || currentToken.isEmpty) {
      return const <String, String>{};
    }
    return <String, String>{'Authorization': 'Bearer $currentToken'};
  }
}

final onlineImageConfigProvider = Provider<OnlineImageConfig>((ref) {
  return OnlineImageConfig(
    baseUrl: ref.watch(onlineBaseUrlProvider),
    token: ref.watch(onlineTokenProvider).value,
  );
});
