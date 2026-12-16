import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'persistence.dart';

const String kAppColorSourceKey = 'appearance.color_source';
const String kAppThemeIntensityKey = 'appearance.theme_intensity';
const String kAppAmoledThemeKey = 'appearance.amoled';

/// 全局配色的 seed 来源。
enum AppColorSource {
  /// 使用 Android 系统 / 壁纸派生的 Material You 配色。
  system,

  /// 使用当前播放曲目封面提取的颜色。
  albumArt;

  static AppColorSource fromName(String? value) {
    for (final source in values) {
      if (source.name == value) return source;
    }
    return AppColorSource.system;
  }
}

class AppColorSourceNotifier extends Notifier<AppColorSource> {
  @override
  AppColorSource build() {
    return AppColorSource.fromName(
      ref.read(sharedPreferencesProvider).getString(kAppColorSourceKey),
    );
  }

  Future<void> select(AppColorSource source) async {
    if (source == state) return;
    state = source;
    await ref
        .read(sharedPreferencesProvider)
        .setString(kAppColorSourceKey, source.name);
  }
}

final appColorSourceProvider =
    NotifierProvider<AppColorSourceNotifier, AppColorSource>(
      AppColorSourceNotifier.new,
    );

/// 主题强度：同时影响 contrast level 与 chroma。
enum AppThemeIntensity {
  standard,
  medium,
  vivid;

  double get contrastLevel => switch (this) {
    AppThemeIntensity.standard => 0.0,
    AppThemeIntensity.medium => 0.12,
    AppThemeIntensity.vivid => 0.22,
  };

  double get chromaMultiplier => switch (this) {
    AppThemeIntensity.standard => 1.0,
    AppThemeIntensity.medium => 1.12,
    AppThemeIntensity.vivid => 1.25,
  };

  static AppThemeIntensity fromName(String? value) {
    for (final intensity in values) {
      if (intensity.name == value) return intensity;
    }
    return AppThemeIntensity.standard;
  }
}

class AppThemeIntensityNotifier extends Notifier<AppThemeIntensity> {
  @override
  AppThemeIntensity build() {
    return AppThemeIntensity.fromName(
      ref.read(sharedPreferencesProvider).getString(kAppThemeIntensityKey),
    );
  }

  Future<void> select(AppThemeIntensity intensity) async {
    if (intensity == state) return;
    state = intensity;
    await ref
        .read(sharedPreferencesProvider)
        .setString(kAppThemeIntensityKey, intensity.name);
  }
}

final appThemeIntensityProvider =
    NotifierProvider<AppThemeIntensityNotifier, AppThemeIntensity>(
      AppThemeIntensityNotifier.new,
    );

/// Whether dark mode should use pure-black AMOLED surfaces.
class AppAmoledNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.read(sharedPreferencesProvider).getBool(kAppAmoledThemeKey) ??
        false;
  }

  Future<void> setEnabled(bool enabled) async {
    if (enabled == state) return;
    state = enabled;
    await ref
        .read(sharedPreferencesProvider)
        .setBool(kAppAmoledThemeKey, enabled);
  }
}

final amoledThemeProvider = NotifierProvider<AppAmoledNotifier, bool>(
  AppAmoledNotifier.new,
);
