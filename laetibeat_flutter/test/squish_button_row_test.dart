import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/skins/expressive/design/design.dart';
import 'package:laetibeat/widgets/player/squish_button_row.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('dark surface transport buttons use container backgrounds', (
    WidgetTester tester,
  ) async {
    final darkScheme = MaterialYouColorScheme.fromSeed(
      const Color(0xFF4C5C78),
      brightness: Brightness.dark,
    );
    await tester.pumpWidget(
      M3EMaterialApp(
        data: AppTheme.dark(colorScheme: darkScheme),
        locale: const Locale('zh'),
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SquishButtonRow(
            isPlaying: true,
            useDarkSurface: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final iconButtons = tester
        .widgetList<M3EIconButton>(find.byType(M3EIconButton))
        .toList();
    expect(iconButtons, hasLength(2));
    for (final button in iconButtons) {
      expect(
        button.decoration!.backgroundColor!.resolve(<WidgetState>{}),
        darkScheme.surfaceContainerHigh,
      );
      expect(
        button.decoration!.foregroundColor!.resolve(<WidgetState>{}),
        darkScheme.onSurface,
      );
    }

    final playButton = tester.widget<M3EButton>(find.byType(M3EButton));
    expect(
      playButton.decoration!.backgroundColor!.resolve(<WidgetState>{}),
      darkScheme.surfaceContainerHighest,
    );
    expect(
      playButton.decoration!.foregroundColor!.resolve(<WidgetState>{}),
      darkScheme.onSurface,
    );
  });
}
