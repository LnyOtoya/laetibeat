import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/features/player/lyric_provider.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/features/settings/lyrics_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const lyrics = Lyrics(
    '[00:01.00]原词',
    translation: '[00:01.00]翻译',
    romanization: '[00:01.00]罗马音',
    timedText: '[1000,1000]<0,1000,0>原词',
  );

  test('selects every supported single-line and paired lyric presentation', () {
    final original = lyricsPresentation(lyrics, LyricsDisplayMode.originalOnly);
    expect(original.rawText, lyrics.rawText);
    expect(original.secondaryText, isNull);
    expect(original.timedText, lyrics.timedText);

    final translation = lyricsPresentation(
      lyrics,
      LyricsDisplayMode.translationOnly,
    );
    expect(translation.rawText, lyrics.translation);
    expect(translation.secondaryText, isNull);
    expect(translation.timedText, isNull);

    final originalTranslation = lyricsPresentation(
      lyrics,
      LyricsDisplayMode.originalTranslation,
    );
    expect(originalTranslation.rawText, lyrics.rawText);
    expect(originalTranslation.secondaryText, lyrics.translation);

    final originalRomanization = lyricsPresentation(
      lyrics,
      LyricsDisplayMode.originalRomanization,
    );
    expect(originalRomanization.rawText, lyrics.rawText);
    expect(originalRomanization.secondaryText, lyrics.romanization);

    final translationRomanization = lyricsPresentation(
      lyrics,
      LyricsDisplayMode.translationRomanization,
    );
    expect(translationRomanization.rawText, lyrics.translation);
    expect(translationRomanization.secondaryText, lyrics.romanization);
  });

  test('falls back to available text when a selected part is missing', () {
    const lyricsWithoutTranslation = Lyrics(
      '[00:01.00]原词',
      romanization: '[00:01.00]罗马音',
    );

    final translationOnly = lyricsPresentation(
      lyricsWithoutTranslation,
      LyricsDisplayMode.translationOnly,
    );
    expect(translationOnly.rawText, lyricsWithoutTranslation.rawText);

    final translationRomanization = lyricsPresentation(
      lyricsWithoutTranslation,
      LyricsDisplayMode.translationRomanization,
    );
    expect(translationRomanization.rawText, lyricsWithoutTranslation.rawText);
    expect(translationRomanization.secondaryText, '[00:01.00]罗马音');
  });

  test(
    'display mode persists and defaults to original plus translation',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      );
      addTearDown(container.dispose);

      expect(
        container.read(lyricsDisplayModeProvider),
        LyricsDisplayMode.originalTranslation,
      );

      await container
          .read(lyricsDisplayModeProvider.notifier)
          .setMode(LyricsDisplayMode.translationRomanization);

      expect(
        container.read(lyricsDisplayModeProvider),
        LyricsDisplayMode.translationRomanization,
      );
      expect(
        preferences.getString(kLyricsDisplayModeKey),
        LyricsDisplayMode.translationRomanization.name,
      );
    },
  );
}
