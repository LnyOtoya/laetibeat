import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../features/settings/lyrics_settings.dart';
import '../../features/settings/song_sort_settings.dart';
import '../../features/settings/song_source_settings.dart';
import '../../l10n/generated/app_localizations.dart';

String lyricsSourceLabel(
  AppLocalizations l10n,
  LyricsSourceId source, {
  bool includingServer = false,
}) {
  return switch (source) {
    LyricsSourceId.tags =>
      includingServer
          ? l10n.lyricsSourceTagsIncludingServer
          : l10n.lyricsSourceTags,
    LyricsSourceId.lrclib => l10n.lyricsSourceLrclib,
    LyricsSourceId.liriqo => l10n.lyricsSourceLiriqo,
  };
}

String lyricsDisplayModeLabel(AppLocalizations l10n, LyricsDisplayMode mode) {
  return switch (mode) {
    LyricsDisplayMode.originalOnly => l10n.lyricsDisplayOriginalOnly,
    LyricsDisplayMode.translationOnly => l10n.lyricsDisplayTranslationOnly,
    LyricsDisplayMode.originalTranslation =>
      l10n.lyricsDisplayOriginalTranslation,
    LyricsDisplayMode.originalRomanization =>
      l10n.lyricsDisplayOriginalRomanization,
    LyricsDisplayMode.translationRomanization =>
      l10n.lyricsDisplayTranslationRomanization,
  };
}

/// 桌面端和移动端共用的歌词来源选择弹窗。
Future<void> showLyricsSourcesPicker(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final settings = ref.read(lyricsSettingsProvider);
  final optionSources = <String, LyricsSourceId>{
    for (final source in LyricsSourceId.values)
      lyricsSourceLabel(
        l10n,
        source,
        includingServer: source == LyricsSourceId.tags,
      ): source,
  };
  final options = optionSources.keys.toList(growable: false);
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.lyricsSource,
    options: options,
    multiSelect: true,
    initialSelection: <String>[
      for (final source in settings.order)
        if (settings.isEnabled(source))
          lyricsSourceLabel(
            l10n,
            source,
            includingServer: source == LyricsSourceId.tags,
          ),
    ],
    icon: const Icon(M3EIcons.lyrics),
  );
  if (picked == null) return;
  final enabled = <LyricsSourceId>{
    for (final value in picked)
      if (optionSources[value] != null) optionSources[value]!,
  };
  await ref.read(lyricsSettingsProvider.notifier).setEnabled(enabled);
}

Future<void> showLyricsDisplayModePicker(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final options = <String, LyricsDisplayMode>{
    for (final mode in LyricsDisplayMode.values)
      lyricsDisplayModeLabel(l10n, mode): mode,
  };
  final current = ref.read(lyricsDisplayModeProvider);
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.lyricsDisplayMode,
    options: options.keys.toList(growable: false),
    initialSelection: <String>[lyricsDisplayModeLabel(l10n, current)],
    icon: const Icon(M3EIcons.lyrics),
  );
  if (picked == null || picked.isEmpty) return;
  final mode = options[picked.first];
  if (mode == null) return;
  await ref.read(lyricsDisplayModeProvider.notifier).setMode(mode);
}

Future<void> showSongSourcePicker(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final current = ref.read(defaultSongSourceProvider);
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.songSource,
    options: SongSources.all,
    initialSelection: <String>[current],
    icon: const Icon(M3EIcons.library_music),
  );
  if (picked == null || picked.isEmpty) return;
  ref.read(defaultSongSourceProvider.notifier).setSource(picked.first);
}

Future<void> showSongSortPicker(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final current = ref.read(defaultSongSortProvider);
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.songSort,
    options: SongSortModes.all,
    initialSelection: <String>[current],
    icon: const Icon(M3EIcons.sort),
  );
  if (picked == null || picked.isEmpty) return;
  ref.read(defaultSongSortProvider.notifier).setMode(picked.first);
}
