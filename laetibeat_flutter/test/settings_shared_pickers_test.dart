import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/features/settings/lyrics_settings.dart';
import 'package:laetibeat/features/settings/theme_mode.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/widgets/settings/appearance_color_pickers.dart';
import 'package:laetibeat/widgets/settings/content_settings_pickers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shared settings pickers use localized labels', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('zh'));

    expect(themeModeLabel(l10n, AppThemeMode.system), '跟随系统');
    expect(lyricsSourceLabel(l10n, LyricsSourceId.tags), '歌词标签');
    expect(
      lyricsSourceLabel(l10n, LyricsSourceId.tags, includingServer: true),
      '歌词标签（包括服务器默认返回）',
    );
    expect(
      lyricsDisplayModeLabel(l10n, LyricsDisplayMode.originalTranslation),
      '原词 + 翻译',
    );
  });
}
