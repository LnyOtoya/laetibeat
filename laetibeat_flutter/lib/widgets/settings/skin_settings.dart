import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../app/skin/app_skin.dart';
import '../../l10n/generated/app_localizations.dart';

String skinLabel(AppLocalizations l10n, AppSkinId skin) {
  return switch (skin) {
    AppSkinId.expressive => l10n.skinExpressive,
    AppSkinId.spotify => l10n.skinSpotify,
  };
}

String skinSupportingText(AppLocalizations l10n, AppSkinId skin) {
  return switch (skin) {
    AppSkinId.expressive => l10n.skinExpressiveSupporting,
    AppSkinId.spotify => l10n.skinSpotifySupporting,
  };
}

IconData skinIcon(AppSkinId skin) {
  return switch (skin) {
    AppSkinId.expressive => M3EIcons.palette,
    AppSkinId.spotify => M3EIcons.music_note,
  };
}
