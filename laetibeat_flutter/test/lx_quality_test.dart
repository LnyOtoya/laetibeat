import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/features/online/lx_track.dart';
import 'package:laetibeat/features/settings/lx_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('online qualities map to the LX fallback ladder', () {
    expect(lxOnlineFallbackQualities('standard'), <String>['128k']);
    expect(lxOnlineFallbackQualities('auto'), <String>['128k']);
    expect(lxOnlineFallbackQualities('high'), <String>['320k', '128k']);
    expect(lxOnlineFallbackQualities('lossless'), <String>[
      'flac',
      '320k',
      '128k',
    ]);
    expect(lxOnlineFallbackQualities('hires'), <String>[
      'flac24bit',
      'flac',
      '320k',
      '128k',
    ]);
    expect(lxOnlineFallbackQualities('master'), <String>[
      'flac24bit',
      'flac',
      '320k',
      '128k',
    ]);
  });

  test('LX default quality supports and persists flac24bit', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(lxDefaultQualityProvider), '128k');
    expect(kLxQualityOptions, contains('flac24bit'));

    container.read(lxDefaultQualityProvider.notifier).setQuality('flac24bit');
    expect(container.read(lxDefaultQualityProvider), 'flac24bit');
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getString(kLxDefaultQualityKey), 'flac24bit');
  });
}
