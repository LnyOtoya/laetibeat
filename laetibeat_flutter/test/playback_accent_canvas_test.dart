import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/skins/expressive/design/theme/app_theme.dart';
import 'package:laetibeat/widgets/player/playback_panel.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estimates how much [foreground] was blended over [surface] to produce
/// [layer]. The accent canvas foreground is always black or white, so the
/// channel with the strongest separation gives a stable blend estimate.
double _blendAlpha(Color surface, Color layer, Color foreground) {
  final int s = surface.toARGB32();
  final int l = layer.toARGB32();
  final int f = foreground.toARGB32();
  double best = 0;
  for (final int shift in <int>[16, 8, 0]) {
    final double sc = ((s >> shift) & 0xFF).toDouble();
    final double lc = ((l >> shift) & 0xFF).toDouble();
    final double fc = ((f >> shift) & 0xFF).toDouble();
    final double delta = fc - sc;
    if (delta.abs() < 64) continue;
    final double alpha = ((lc - sc) / delta).abs();
    if (alpha > best) best = alpha;
  }
  return best;
}

double _contrastRatio(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double lighter = la > lb ? la : lb;
  final double darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

Future<M3EColorScheme> _pumpAccentScheme(
  WidgetTester tester, {
  required bool dark,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();

  late M3EColorScheme scheme;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackCoverProvider.overrideWith(
          (ref) async => PlaybackCover(
            Uint8List(0),
            const Color(0xFFE91E63),
            isMonochrome: false,
          ),
        ),
      ],
      child: M3EMaterialApp(
        data: dark ? AppTheme.dark() : AppTheme.light(),
        home: PlaybackCoverScope(
          accentCanvas: true,
          child: Builder(
            builder: (BuildContext context) {
              scheme = M3ETheme.of(context).colorScheme;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return scheme;
}

void main() {
  testWidgets('accent canvas control containers stay visible on vivid art', (
    WidgetTester tester,
  ) async {
    final M3EColorScheme scheme = await _pumpAccentScheme(tester, dark: false);

    final Color surface = scheme.surface;
    final Color foreground = scheme.onSurface;
    expect(surface, isNot(foreground));
    expect(foreground.computeLuminance(), anyOf(0.0, 1.0));

    expect(
      _blendAlpha(surface, scheme.surfaceContainerLow, foreground),
      greaterThanOrEqualTo(0.07),
    );
    expect(
      _blendAlpha(surface, scheme.surfaceContainer, foreground),
      greaterThanOrEqualTo(0.13),
    );
    expect(
      _blendAlpha(surface, scheme.surfaceContainerHigh, foreground),
      greaterThanOrEqualTo(0.19),
    );
    expect(
      _blendAlpha(surface, scheme.secondaryContainer, foreground),
      greaterThanOrEqualTo(0.17),
    );
    expect(
      _blendAlpha(surface, scheme.primaryContainer, foreground),
      greaterThanOrEqualTo(0.21),
    );
  });

  testWidgets('dark accent canvas keeps a dark background with light text', (
    WidgetTester tester,
  ) async {
    final M3EColorScheme scheme = await _pumpAccentScheme(tester, dark: true);

    expect(scheme.brightness, Brightness.dark);
    expect(scheme.surface.computeLuminance(), lessThan(0.18));
    expect(scheme.onSurface.computeLuminance(), greaterThan(0.9));
    expect(_contrastRatio(scheme.surface, scheme.onSurface), greaterThan(4.5));
    expect(
      _blendAlpha(scheme.surface, scheme.surfaceContainer, scheme.onSurface),
      greaterThanOrEqualTo(0.13),
    );
    expect(
      _blendAlpha(
        scheme.surface,
        scheme.secondaryContainer,
        scheme.onSurface,
      ),
      greaterThanOrEqualTo(0.17),
    );
  });
}
