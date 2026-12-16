import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../features/online/online_image.dart';
import '../skins/expressive/design/design.dart';

Widget _coverPlaceholder(M3EColorScheme scheme, double size) {
  return ColoredBox(
    color: scheme.secondaryContainer,
    child: Icon(
      M3EIcons.music_note,
      size: size * 0.45,
      color: scheme.onSecondaryContainer,
    ),
  );
}

/// 在线音源封面（本机代理加载，失败时回退音符图标）。
class OnlineCover extends ConsumerWidget {
  const OnlineCover({
    super.key,
    required this.url,
    this.size = 44,
    this.borderRadius,
  });

  final String? url;
  final double size;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final imageConfig = ref.watch(onlineImageConfigProvider);
    final value = url?.trim() ?? '';
    final proxyUrl = value.isEmpty ? null : imageConfig.proxyUrl(value);
    return ClipRRect(
      borderRadius: borderRadius ?? AppRadii.smAll,
      child: SizedBox.square(
        dimension: size,
        child: proxyUrl == null
            ? _coverPlaceholder(scheme, size)
            : Image.network(
                proxyUrl,
                headers: imageConfig.headers,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                fit: BoxFit.cover,
                errorBuilder:
                    (BuildContext context, Object error, StackTrace? stack) {
                      return _coverPlaceholder(scheme, size);
                    },
              ),
      ),
    );
  }
}
