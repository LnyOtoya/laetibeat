import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Laetibeat'**
  String get appTitle;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTitle;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// No description provided for @searchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// No description provided for @navDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get navDiscover;

  /// No description provided for @discoverSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Explore new music'**
  String get discoverSubtitle;

  /// No description provided for @discoverEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Discovery is coming soon'**
  String get discoverEmptyTitle;

  /// No description provided for @discoverEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Recommendations, charts, and fresh finds will appear here'**
  String get discoverEmptyMessage;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search music'**
  String get searchHint;

  /// No description provided for @switchSearchSource.
  ///
  /// In en, this message translates to:
  /// **'Switch search source'**
  String get switchSearchSource;

  /// No description provided for @actionMusicSources.
  ///
  /// In en, this message translates to:
  /// **'Music sources'**
  String get actionMusicSources;

  /// No description provided for @actionStatistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get actionStatistics;

  /// No description provided for @actionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get actionSettings;

  /// No description provided for @librarySongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get librarySongs;

  /// No description provided for @libraryPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get libraryPlaylists;

  /// No description provided for @libraryArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get libraryArtists;

  /// No description provided for @libraryAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get libraryAlbums;

  /// No description provided for @libraryPodcasts.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get libraryPodcasts;

  /// No description provided for @libraryAllSongs.
  ///
  /// In en, this message translates to:
  /// **'All songs'**
  String get libraryAllSongs;

  /// No description provided for @libraryBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get libraryBrowse;

  /// No description provided for @librarySourceAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get librarySourceAll;

  /// No description provided for @librarySourceLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get librarySourceLocal;

  /// No description provided for @librarySourceLx.
  ///
  /// In en, this message translates to:
  /// **'LX'**
  String get librarySourceLx;

  /// No description provided for @libraryNoSources.
  ///
  /// In en, this message translates to:
  /// **'No music sources configured'**
  String get libraryNoSources;

  /// No description provided for @librarySongsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} songs'**
  String librarySongsCount(int count);

  /// No description provided for @libraryAlbumsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} albums'**
  String libraryAlbumsCount(int count);

  /// No description provided for @libraryArtistsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} artists'**
  String libraryArtistsCount(int count);

  /// No description provided for @libraryPlaylistsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} playlists'**
  String libraryPlaylistsCount(int count);

  /// No description provided for @playlistNew.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get playlistNew;

  /// No description provided for @playlistSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get playlistSubscribe;

  /// No description provided for @playlistSubscribed.
  ///
  /// In en, this message translates to:
  /// **'Subscribed'**
  String get playlistSubscribed;

  /// No description provided for @playlistSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get playlistSync;

  /// No description provided for @playlistSyncConfirm.
  ///
  /// In en, this message translates to:
  /// **'Syncing will overwrite local changes with the latest platform content. Continue?'**
  String get playlistSyncConfirm;

  /// No description provided for @playlistSyncSuccess.
  ///
  /// In en, this message translates to:
  /// **'Sync complete'**
  String get playlistSyncSuccess;

  /// No description provided for @playlistSubscribeSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscribed'**
  String get playlistSubscribeSuccess;

  /// No description provided for @playlistName.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get playlistName;

  /// No description provided for @playlistRename.
  ///
  /// In en, this message translates to:
  /// **'Rename playlist'**
  String get playlistRename;

  /// No description provided for @playlistDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get playlistDelete;

  /// No description provided for @playlistDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist \"{name}\"?'**
  String playlistDeleteConfirm(String name);

  /// No description provided for @playlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No playlists'**
  String get playlistEmpty;

  /// No description provided for @playlistEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a playlist to start organizing your music'**
  String get playlistEmptySubtitle;

  /// No description provided for @playlistChooseSource.
  ///
  /// In en, this message translates to:
  /// **'Choose playlist type'**
  String get playlistChooseSource;

  /// No description provided for @playlistCreateLocal.
  ///
  /// In en, this message translates to:
  /// **'Local playlist'**
  String get playlistCreateLocal;

  /// No description provided for @playlistCreateSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Subsonic playlist'**
  String get playlistCreateSubsonic;

  /// No description provided for @playlistRemoveTrack.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get playlistRemoveTrack;

  /// No description provided for @playlistAddTracks.
  ///
  /// In en, this message translates to:
  /// **'Add songs'**
  String get playlistAddTracks;

  /// No description provided for @playlistNoTracks.
  ///
  /// In en, this message translates to:
  /// **'This playlist has no songs'**
  String get playlistNoTracks;

  /// No description provided for @playlistAlreadyContains.
  ///
  /// In en, this message translates to:
  /// **'Song is already in the playlist'**
  String get playlistAlreadyContains;

  /// No description provided for @playlistAddedCount.
  ///
  /// In en, this message translates to:
  /// **'Added {count} songs'**
  String playlistAddedCount(int count);

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get actionRename;

  /// No description provided for @appearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceTitle;

  /// No description provided for @displayGroup.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get displayGroup;

  /// No description provided for @highRefreshRate.
  ///
  /// In en, this message translates to:
  /// **'High refresh rate'**
  String get highRefreshRate;

  /// No description provided for @highRefreshRateSupporting.
  ///
  /// In en, this message translates to:
  /// **'Request the device\'s highest refresh rate; system power and thermal policies may still lower it'**
  String get highRefreshRateSupporting;

  /// No description provided for @songSource.
  ///
  /// In en, this message translates to:
  /// **'Song source'**
  String get songSource;

  /// No description provided for @songSourceSupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose the default source filter for song lists'**
  String get songSourceSupporting;

  /// No description provided for @songSort.
  ///
  /// In en, this message translates to:
  /// **'Song sorting'**
  String get songSort;

  /// No description provided for @songSortSupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose the default song sorting method'**
  String get songSortSupporting;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose the app display language'**
  String get languageSupporting;

  /// No description provided for @languageDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageDialogTitle;

  /// No description provided for @appThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'App theme'**
  String get appThemeTitle;

  /// No description provided for @appThemeSupporting.
  ///
  /// In en, this message translates to:
  /// **'Switch between light and dark, or follow the system default'**
  String get appThemeSupporting;

  /// No description provided for @skinSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Interface theme'**
  String get skinSettingsTitle;

  /// No description provided for @skinExpressive.
  ///
  /// In en, this message translates to:
  /// **'Material 3 Expressive'**
  String get skinExpressive;

  /// No description provided for @skinExpressiveSupporting.
  ///
  /// In en, this message translates to:
  /// **'Default theme'**
  String get skinExpressiveSupporting;

  /// No description provided for @skinSpotify.
  ///
  /// In en, this message translates to:
  /// **'Spotify'**
  String get skinSpotify;

  /// No description provided for @skinSpotifySupporting.
  ///
  /// In en, this message translates to:
  /// **'Preview theme'**
  String get skinSpotifySupporting;

  /// No description provided for @colorPaletteGroup.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get colorPaletteGroup;

  /// No description provided for @colorPaletteStyle.
  ///
  /// In en, this message translates to:
  /// **'Palette style'**
  String get colorPaletteStyle;

  /// No description provided for @colorPaletteStyleDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Palette style'**
  String get colorPaletteStyleDialogTitle;

  /// No description provided for @colorPaletteSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system (default)'**
  String get colorPaletteSystem;

  /// No description provided for @colorPaletteTonalSpot.
  ///
  /// In en, this message translates to:
  /// **'Tonal Spot'**
  String get colorPaletteTonalSpot;

  /// No description provided for @colorPaletteFidelity.
  ///
  /// In en, this message translates to:
  /// **'Fidelity'**
  String get colorPaletteFidelity;

  /// No description provided for @colorPaletteContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get colorPaletteContent;

  /// No description provided for @colorPaletteVibrant.
  ///
  /// In en, this message translates to:
  /// **'Vibrant'**
  String get colorPaletteVibrant;

  /// No description provided for @colorPaletteExpressive.
  ///
  /// In en, this message translates to:
  /// **'Expressive'**
  String get colorPaletteExpressive;

  /// No description provided for @colorPaletteNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get colorPaletteNeutral;

  /// No description provided for @colorPaletteMonochrome.
  ///
  /// In en, this message translates to:
  /// **'Monochrome'**
  String get colorPaletteMonochrome;

  /// No description provided for @colorPaletteRainbow.
  ///
  /// In en, this message translates to:
  /// **'Rainbow'**
  String get colorPaletteRainbow;

  /// No description provided for @colorPaletteFruitSalad.
  ///
  /// In en, this message translates to:
  /// **'Fruit Salad'**
  String get colorPaletteFruitSalad;

  /// No description provided for @colorSource.
  ///
  /// In en, this message translates to:
  /// **'Color source'**
  String get colorSource;

  /// No description provided for @colorSourceDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Color source'**
  String get colorSourceDialogTitle;

  /// No description provided for @colorSourceSystem.
  ///
  /// In en, this message translates to:
  /// **'System colors'**
  String get colorSourceSystem;

  /// No description provided for @colorSourceAlbumArt.
  ///
  /// In en, this message translates to:
  /// **'Album artwork'**
  String get colorSourceAlbumArt;

  /// No description provided for @themeIntensity.
  ///
  /// In en, this message translates to:
  /// **'Theme intensity'**
  String get themeIntensity;

  /// No description provided for @themeIntensityDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme intensity'**
  String get themeIntensityDialogTitle;

  /// No description provided for @themeIntensityStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get themeIntensityStandard;

  /// No description provided for @themeIntensityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get themeIntensityMedium;

  /// No description provided for @themeIntensityVivid.
  ///
  /// In en, this message translates to:
  /// **'Vivid'**
  String get themeIntensityVivid;

  /// No description provided for @amoledTheme.
  ///
  /// In en, this message translates to:
  /// **'AMOLED dark'**
  String get amoledTheme;

  /// No description provided for @amoledThemeSupporting.
  ///
  /// In en, this message translates to:
  /// **'Use pure black surfaces in dark mode'**
  String get amoledThemeSupporting;

  /// No description provided for @coverShape.
  ///
  /// In en, this message translates to:
  /// **'Cover shape'**
  String get coverShape;

  /// No description provided for @searchCoverShape.
  ///
  /// In en, this message translates to:
  /// **'Search cover shape'**
  String get searchCoverShape;

  /// No description provided for @searchCoverShapeSupporting.
  ///
  /// In en, this message translates to:
  /// **'M3E shape used by song covers in search results'**
  String get searchCoverShapeSupporting;

  /// No description provided for @coverShapeSupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose the shape used for the now playing cover'**
  String get coverShapeSupporting;

  /// No description provided for @coverShapeDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Cover shape'**
  String get coverShapeDialogTitle;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get themeSystem;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get languageSystem;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'简体中文'**
  String get languageChinese;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsGroupInterface.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get settingsGroupInterface;

  /// No description provided for @settingsGroupPlayerContent.
  ///
  /// In en, this message translates to:
  /// **'Player & content'**
  String get settingsGroupPlayerContent;

  /// No description provided for @settingsGroupPersonalization.
  ///
  /// In en, this message translates to:
  /// **'Personalization'**
  String get settingsGroupPersonalization;

  /// No description provided for @settingsGroupPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsGroupPlayback;

  /// No description provided for @settingsGroupDataAccounts.
  ///
  /// In en, this message translates to:
  /// **'Data & accounts'**
  String get settingsGroupDataAccounts;

  /// No description provided for @settingsGroupSystemAbout.
  ///
  /// In en, this message translates to:
  /// **'System & about'**
  String get settingsGroupSystemAbout;

  /// No description provided for @settingsGroupSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsGroupSystem;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsAppearanceSupporting.
  ///
  /// In en, this message translates to:
  /// **'Theme, language and artwork'**
  String get settingsAppearanceSupporting;

  /// No description provided for @settingsPlaybackAudio.
  ///
  /// In en, this message translates to:
  /// **'Playback & audio'**
  String get settingsPlaybackAudio;

  /// No description provided for @settingsPlaybackAudioSupporting.
  ///
  /// In en, this message translates to:
  /// **'Equalizer and fade controls'**
  String get settingsPlaybackAudioSupporting;

  /// No description provided for @settingsContent.
  ///
  /// In en, this message translates to:
  /// **'Library & lyrics'**
  String get settingsContent;

  /// No description provided for @settingsContentSupporting.
  ///
  /// In en, this message translates to:
  /// **'Local library, lyrics, and list/search preferences'**
  String get settingsContentSupporting;

  /// No description provided for @settingsSourcesAccounts.
  ///
  /// In en, this message translates to:
  /// **'Sources & accounts'**
  String get settingsSourcesAccounts;

  /// No description provided for @settingsSourcesAccountsSupporting.
  ///
  /// In en, this message translates to:
  /// **'Switch sources, sign in and manage services'**
  String get settingsSourcesAccountsSupporting;

  /// No description provided for @settingsStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage & cache'**
  String get settingsStorage;

  /// No description provided for @cacheCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current cache'**
  String get cacheCurrent;

  /// No description provided for @cacheLocalLabel.
  ///
  /// In en, this message translates to:
  /// **'Local cache'**
  String get cacheLocalLabel;

  /// No description provided for @cacheSubsonicLabel.
  ///
  /// In en, this message translates to:
  /// **'Subsonic cache'**
  String get cacheSubsonicLabel;

  /// No description provided for @cacheLxLabel.
  ///
  /// In en, this message translates to:
  /// **'LX cache'**
  String get cacheLxLabel;

  /// No description provided for @cacheUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get cacheUnlimited;

  /// No description provided for @cacheClean.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get cacheClean;

  /// No description provided for @cacheRescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get cacheRescan;

  /// No description provided for @cacheClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Clear failed: {error}'**
  String cacheClearFailed(String error);

  /// No description provided for @cacheManagement.
  ///
  /// In en, this message translates to:
  /// **'Cache management'**
  String get cacheManagement;

  /// No description provided for @cacheOverview.
  ///
  /// In en, this message translates to:
  /// **'Cache overview'**
  String get cacheOverview;

  /// No description provided for @cacheUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get cacheUsed;

  /// No description provided for @cacheTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get cacheTotal;

  /// No description provided for @cacheFreeSpace.
  ///
  /// In en, this message translates to:
  /// **'Free up space'**
  String get cacheFreeSpace;

  /// No description provided for @cacheTotalSize.
  ///
  /// In en, this message translates to:
  /// **'Total cache size'**
  String get cacheTotalSize;

  /// No description provided for @cacheLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics cache'**
  String get cacheLyrics;

  /// No description provided for @cacheCovers.
  ///
  /// In en, this message translates to:
  /// **'Cover cache'**
  String get cacheCovers;

  /// No description provided for @cacheOther.
  ///
  /// In en, this message translates to:
  /// **'Other cache'**
  String get cacheOther;

  /// No description provided for @clearAllCaches.
  ///
  /// In en, this message translates to:
  /// **'Clear all caches'**
  String get clearAllCaches;

  /// No description provided for @cacheLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get cacheLocal;

  /// No description provided for @cacheSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Subsonic'**
  String get cacheSubsonic;

  /// No description provided for @cacheLx.
  ///
  /// In en, this message translates to:
  /// **'LX'**
  String get cacheLx;

  /// No description provided for @cacheOnline.
  ///
  /// In en, this message translates to:
  /// **'Online API cache'**
  String get cacheOnline;

  /// No description provided for @cacheOnlineLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to {mb} MB per source'**
  String cacheOnlineLimit(int mb);

  /// No description provided for @cacheOnlineFiles.
  ///
  /// In en, this message translates to:
  /// **'{count} cached responses'**
  String cacheOnlineFiles(int count);

  /// No description provided for @clearOnlineCache.
  ///
  /// In en, this message translates to:
  /// **'Clear online cache'**
  String get clearOnlineCache;

  /// No description provided for @cacheNetease.
  ///
  /// In en, this message translates to:
  /// **'NetEase'**
  String get cacheNetease;

  /// No description provided for @cacheLimit.
  ///
  /// In en, this message translates to:
  /// **'Cache limit'**
  String get cacheLimit;

  /// No description provided for @clearGroupCache.
  ///
  /// In en, this message translates to:
  /// **'Clear group cache'**
  String get clearGroupCache;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared'**
  String get cacheCleared;

  /// No description provided for @cacheScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to read cache information'**
  String get cacheScanFailed;

  /// No description provided for @settingsStorageSupporting.
  ///
  /// In en, this message translates to:
  /// **'Cache management'**
  String get settingsStorageSupporting;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsAboutSupporting.
  ///
  /// In en, this message translates to:
  /// **'Current version'**
  String get settingsAboutSupporting;

  /// No description provided for @searchLyrics.
  ///
  /// In en, this message translates to:
  /// **'Search lyrics'**
  String get searchLyrics;

  /// No description provided for @lyricsSearchTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Song title'**
  String get lyricsSearchTitleLabel;

  /// No description provided for @lyricsSearchArtistLabel.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get lyricsSearchArtistLabel;

  /// No description provided for @lyricsSearchCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get lyricsSearchCancel;

  /// No description provided for @lyricsSearchConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get lyricsSearchConfirm;

  /// No description provided for @lyricsSearchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No lyrics found'**
  String get lyricsSearchNoResults;

  /// No description provided for @lyricsSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to search lyrics'**
  String get lyricsSearchFailed;

  /// No description provided for @lyricsSearchShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get lyricsSearchShowMore;

  /// No description provided for @lyricsSearchCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get lyricsSearchCollapse;

  /// No description provided for @lyricsHasTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get lyricsHasTranslation;

  /// No description provided for @lyricsSyncWord.
  ///
  /// In en, this message translates to:
  /// **'Word'**
  String get lyricsSyncWord;

  /// No description provided for @lyricsSyncLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get lyricsSyncLine;

  /// No description provided for @lyricsSyncStatic.
  ///
  /// In en, this message translates to:
  /// **'Static'**
  String get lyricsSyncStatic;

  /// No description provided for @shufflePlaying.
  ///
  /// In en, this message translates to:
  /// **'Shuffle playing'**
  String get shufflePlaying;

  /// No description provided for @equalizer.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get equalizer;

  /// No description provided for @equalizerEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable equalizer'**
  String get equalizerEnabled;

  /// No description provided for @equalizerSupporting.
  ///
  /// In en, this message translates to:
  /// **'Adjust 10 bands; swipe left or right for more'**
  String get equalizerSupporting;

  /// No description provided for @equalizerReset.
  ///
  /// In en, this message translates to:
  /// **'Reset equalizer'**
  String get equalizerReset;

  /// No description provided for @equalizerPresets.
  ///
  /// In en, this message translates to:
  /// **'Equalizer presets'**
  String get equalizerPresets;

  /// No description provided for @equalizerPresetFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get equalizerPresetFlat;

  /// No description provided for @equalizerPresetBassBoost.
  ///
  /// In en, this message translates to:
  /// **'Bass Boost'**
  String get equalizerPresetBassBoost;

  /// No description provided for @equalizerPresetVocal.
  ///
  /// In en, this message translates to:
  /// **'Vocal'**
  String get equalizerPresetVocal;

  /// No description provided for @equalizerPresetTrebleBoost.
  ///
  /// In en, this message translates to:
  /// **'Treble Boost'**
  String get equalizerPresetTrebleBoost;

  /// No description provided for @mseb.
  ///
  /// In en, this message translates to:
  /// **'MSEB'**
  String get mseb;

  /// No description provided for @msebEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable MSEB'**
  String get msebEnabled;

  /// No description provided for @msebSupporting.
  ///
  /// In en, this message translates to:
  /// **'Parametric tone controls inspired by MageSound 8-Ball'**
  String get msebSupporting;

  /// No description provided for @msebExclusiveHint.
  ///
  /// In en, this message translates to:
  /// **'MSEB and the 10-band equalizer are mutually exclusive'**
  String get msebExclusiveHint;

  /// No description provided for @msebReset.
  ///
  /// In en, this message translates to:
  /// **'Reset MSEB'**
  String get msebReset;

  /// No description provided for @msebPresets.
  ///
  /// In en, this message translates to:
  /// **'MSEB presets'**
  String get msebPresets;

  /// No description provided for @msebPresetFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get msebPresetFlat;

  /// No description provided for @msebPresetVocal.
  ///
  /// In en, this message translates to:
  /// **'Vocal'**
  String get msebPresetVocal;

  /// No description provided for @msebPresetWarm.
  ///
  /// In en, this message translates to:
  /// **'Warm'**
  String get msebPresetWarm;

  /// No description provided for @msebPresetBright.
  ///
  /// In en, this message translates to:
  /// **'Bright'**
  String get msebPresetBright;

  /// No description provided for @msebBandTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get msebBandTemperature;

  /// No description provided for @msebBandBassExtension.
  ///
  /// In en, this message translates to:
  /// **'Bass ext.'**
  String get msebBandBassExtension;

  /// No description provided for @msebBandBassTexture.
  ///
  /// In en, this message translates to:
  /// **'Bass texture'**
  String get msebBandBassTexture;

  /// No description provided for @msebBandNoteThickness.
  ///
  /// In en, this message translates to:
  /// **'Thickness'**
  String get msebBandNoteThickness;

  /// No description provided for @msebBandVocals.
  ///
  /// In en, this message translates to:
  /// **'Vocals'**
  String get msebBandVocals;

  /// No description provided for @msebBandFemaleOvertones.
  ///
  /// In en, this message translates to:
  /// **'Overtones'**
  String get msebBandFemaleOvertones;

  /// No description provided for @msebBandSibilanceLf.
  ///
  /// In en, this message translates to:
  /// **'Sibilance L'**
  String get msebBandSibilanceLf;

  /// No description provided for @msebBandSibilanceHf.
  ///
  /// In en, this message translates to:
  /// **'Sibilance H'**
  String get msebBandSibilanceHf;

  /// No description provided for @msebBandImpulseResponse.
  ///
  /// In en, this message translates to:
  /// **'Impulse'**
  String get msebBandImpulseResponse;

  /// No description provided for @msebBandAir.
  ///
  /// In en, this message translates to:
  /// **'Air'**
  String get msebBandAir;

  /// No description provided for @loudnessNormalization.
  ///
  /// In en, this message translates to:
  /// **'Loudness normalization'**
  String get loudnessNormalization;

  /// No description provided for @loudnessMode.
  ///
  /// In en, this message translates to:
  /// **'Loudness mode'**
  String get loudnessMode;

  /// No description provided for @loudnessSupporting.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain uses file tags; dynamic loudness works for untagged and online audio'**
  String get loudnessSupporting;

  /// No description provided for @loudnessModeOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get loudnessModeOff;

  /// No description provided for @loudnessModeTrack.
  ///
  /// In en, this message translates to:
  /// **'Per track'**
  String get loudnessModeTrack;

  /// No description provided for @loudnessModeAlbum.
  ///
  /// In en, this message translates to:
  /// **'Per album'**
  String get loudnessModeAlbum;

  /// No description provided for @loudnessModeDynamic.
  ///
  /// In en, this message translates to:
  /// **'Dynamic'**
  String get loudnessModeDynamic;

  /// No description provided for @loudnessPreamp.
  ///
  /// In en, this message translates to:
  /// **'Preamp'**
  String get loudnessPreamp;

  /// No description provided for @loudnessFallback.
  ///
  /// In en, this message translates to:
  /// **'Fallback gain'**
  String get loudnessFallback;

  /// No description provided for @loudnessTarget.
  ///
  /// In en, this message translates to:
  /// **'Target loudness'**
  String get loudnessTarget;

  /// No description provided for @bassEnhancement.
  ///
  /// In en, this message translates to:
  /// **'Bass enhancement'**
  String get bassEnhancement;

  /// No description provided for @bassEnhancementEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enable bass enhancement'**
  String get bassEnhancementEnabled;

  /// No description provided for @bassEnhancementSupporting.
  ///
  /// In en, this message translates to:
  /// **'Create perceived low-end extension with virtual bass'**
  String get bassEnhancementSupporting;

  /// No description provided for @bassEnhancementIntensity.
  ///
  /// In en, this message translates to:
  /// **'Bass intensity'**
  String get bassEnhancementIntensity;

  /// No description provided for @dynamicsControl.
  ///
  /// In en, this message translates to:
  /// **'Dynamics & distortion control'**
  String get dynamicsControl;

  /// No description provided for @compressor.
  ///
  /// In en, this message translates to:
  /// **'Compressor'**
  String get compressor;

  /// No description provided for @compressorSupporting.
  ///
  /// In en, this message translates to:
  /// **'Reduce dynamic range and keep quiet details audible'**
  String get compressorSupporting;

  /// No description provided for @compressorThreshold.
  ///
  /// In en, this message translates to:
  /// **'Threshold'**
  String get compressorThreshold;

  /// No description provided for @compressorRatio.
  ///
  /// In en, this message translates to:
  /// **'Ratio'**
  String get compressorRatio;

  /// No description provided for @limiter.
  ///
  /// In en, this message translates to:
  /// **'Limiter'**
  String get limiter;

  /// No description provided for @limiterSupporting.
  ///
  /// In en, this message translates to:
  /// **'Prevent clipping and distortion at the output'**
  String get limiterSupporting;

  /// No description provided for @limiterCeiling.
  ///
  /// In en, this message translates to:
  /// **'Output ceiling'**
  String get limiterCeiling;

  /// No description provided for @spatialAudio.
  ///
  /// In en, this message translates to:
  /// **'Spatial audio'**
  String get spatialAudio;

  /// No description provided for @spatialExclusiveHint.
  ///
  /// In en, this message translates to:
  /// **'Stereo widening, spatial ambience, and surround are mutually exclusive'**
  String get spatialExclusiveHint;

  /// No description provided for @stereoWiden.
  ///
  /// In en, this message translates to:
  /// **'Stereo widening'**
  String get stereoWiden;

  /// No description provided for @stereoWidenSupporting.
  ///
  /// In en, this message translates to:
  /// **'Increase the difference between left and right channels'**
  String get stereoWidenSupporting;

  /// No description provided for @stereoWidenIntensity.
  ///
  /// In en, this message translates to:
  /// **'Widening intensity'**
  String get stereoWidenIntensity;

  /// No description provided for @spatialAmbience.
  ///
  /// In en, this message translates to:
  /// **'Spatial ambience'**
  String get spatialAmbience;

  /// No description provided for @spatialAmbienceSupporting.
  ///
  /// In en, this message translates to:
  /// **'Add a subtle room-like sense of space with early reflections'**
  String get spatialAmbienceSupporting;

  /// No description provided for @spatialAmbienceIntensity.
  ///
  /// In en, this message translates to:
  /// **'Ambience intensity'**
  String get spatialAmbienceIntensity;

  /// No description provided for @surroundSound.
  ///
  /// In en, this message translates to:
  /// **'Surround sound'**
  String get surroundSound;

  /// No description provided for @surroundSupporting.
  ///
  /// In en, this message translates to:
  /// **'Upmix stereo audio to 5.1 surround'**
  String get surroundSupporting;

  /// No description provided for @surroundIntensity.
  ///
  /// In en, this message translates to:
  /// **'Surround intensity'**
  String get surroundIntensity;

  /// No description provided for @audioProcessing.
  ///
  /// In en, this message translates to:
  /// **'Audio processing'**
  String get audioProcessing;

  /// No description provided for @audioOutput.
  ///
  /// In en, this message translates to:
  /// **'Audio output'**
  String get audioOutput;

  /// No description provided for @audioOutputSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'Use the system default output device'**
  String get audioOutputSystemDefault;

  /// No description provided for @fadeInOut.
  ///
  /// In en, this message translates to:
  /// **'Fade in/out'**
  String get fadeInOut;

  /// No description provided for @fadeInOutSupporting.
  ///
  /// In en, this message translates to:
  /// **'Fade out near the end and fade in when a track starts'**
  String get fadeInOutSupporting;

  /// No description provided for @fadeInOutToggleSupporting.
  ///
  /// In en, this message translates to:
  /// **'Smoothly adjust volume when changing tracks or pausing'**
  String get fadeInOutToggleSupporting;

  /// No description provided for @fadeIn.
  ///
  /// In en, this message translates to:
  /// **'Fade in'**
  String get fadeIn;

  /// No description provided for @fadeOut.
  ///
  /// In en, this message translates to:
  /// **'Fade out'**
  String get fadeOut;

  /// No description provided for @gaplessPlayback.
  ///
  /// In en, this message translates to:
  /// **'Gapless playback'**
  String get gaplessPlayback;

  /// No description provided for @gaplessPlaybackSupporting.
  ///
  /// In en, this message translates to:
  /// **'Play adjacent tracks without silence and preload the next track'**
  String get gaplessPlaybackSupporting;

  /// No description provided for @lyricsGroup.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyricsGroup;

  /// No description provided for @lyricsSource.
  ///
  /// In en, this message translates to:
  /// **'Lyrics source'**
  String get lyricsSource;

  /// No description provided for @lyricsSourceSupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose which lyrics sources are enabled'**
  String get lyricsSourceSupporting;

  /// No description provided for @lyricsSourceTags.
  ///
  /// In en, this message translates to:
  /// **'Lyrics tags'**
  String get lyricsSourceTags;

  /// No description provided for @lyricsSourceTagsIncludingServer.
  ///
  /// In en, this message translates to:
  /// **'Lyrics tags (including server default)'**
  String get lyricsSourceTagsIncludingServer;

  /// No description provided for @lyricsSourceLrclib.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB'**
  String get lyricsSourceLrclib;

  /// No description provided for @lyricsSourceLiriqo.
  ///
  /// In en, this message translates to:
  /// **'LiriQo'**
  String get lyricsSourceLiriqo;

  /// No description provided for @closeLyricsPriority.
  ///
  /// In en, this message translates to:
  /// **'Close lyrics source priority'**
  String get closeLyricsPriority;

  /// No description provided for @lyricsPriorityHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press and drag to reorder'**
  String get lyricsPriorityHint;

  /// No description provided for @lyricsReorderHandle.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder lyrics sources'**
  String get lyricsReorderHandle;

  /// No description provided for @lyricsPriority.
  ///
  /// In en, this message translates to:
  /// **'Lyrics source priority'**
  String get lyricsPriority;

  /// No description provided for @lyricsPrioritySupporting.
  ///
  /// In en, this message translates to:
  /// **'Reorder lyrics sources by preference'**
  String get lyricsPrioritySupporting;

  /// No description provided for @lyricsDisplayMode.
  ///
  /// In en, this message translates to:
  /// **'Lyrics display'**
  String get lyricsDisplayMode;

  /// No description provided for @lyricsDisplayOriginalOnly.
  ///
  /// In en, this message translates to:
  /// **'Original only'**
  String get lyricsDisplayOriginalOnly;

  /// No description provided for @lyricsDisplayTranslationOnly.
  ///
  /// In en, this message translates to:
  /// **'Translation only'**
  String get lyricsDisplayTranslationOnly;

  /// No description provided for @lyricsDisplayOriginalTranslation.
  ///
  /// In en, this message translates to:
  /// **'Original + translation'**
  String get lyricsDisplayOriginalTranslation;

  /// No description provided for @lyricsDisplayOriginalRomanization.
  ///
  /// In en, this message translates to:
  /// **'Original + romanization'**
  String get lyricsDisplayOriginalRomanization;

  /// No description provided for @lyricsDisplayTranslationRomanization.
  ///
  /// In en, this message translates to:
  /// **'Translation + romanization'**
  String get lyricsDisplayTranslationRomanization;

  /// No description provided for @syncScanGroup.
  ///
  /// In en, this message translates to:
  /// **'Sync & scan'**
  String get syncScanGroup;

  /// No description provided for @chooseLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose local library'**
  String get chooseLocalLibrary;

  /// No description provided for @chooseLocalLibrarySupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose the folder that contains your music'**
  String get chooseLocalLibrarySupporting;

  /// No description provided for @chooseLibrary.
  ///
  /// In en, this message translates to:
  /// **'Choose library'**
  String get chooseLibrary;

  /// No description provided for @syncDatabase.
  ///
  /// In en, this message translates to:
  /// **'Sync database'**
  String get syncDatabase;

  /// No description provided for @downloadDirectory.
  ///
  /// In en, this message translates to:
  /// **'Download folder'**
  String get downloadDirectory;

  /// No description provided for @downloadDirectorySupporting.
  ///
  /// In en, this message translates to:
  /// **'Choose where downloaded songs are saved'**
  String get downloadDirectorySupporting;

  /// No description provided for @downloadDirectoryNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Not selected'**
  String get downloadDirectoryNotSelected;

  /// No description provided for @downloadDirectoryOutsideLibrary.
  ///
  /// In en, this message translates to:
  /// **'This folder is outside the current music library'**
  String get downloadDirectoryOutsideLibrary;

  /// No description provided for @musicSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Music sources'**
  String get musicSourcesTitle;

  /// No description provided for @openSubsonicDescription.
  ///
  /// In en, this message translates to:
  /// **'Connect to an OpenSubsonic-compatible server, such as Navidrome.'**
  String get openSubsonicDescription;

  /// No description provided for @notAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available yet'**
  String get notAvailable;

  /// No description provided for @sourceJellyfin.
  ///
  /// In en, this message translates to:
  /// **'Jellyfin'**
  String get sourceJellyfin;

  /// No description provided for @sourceEmbyMusic.
  ///
  /// In en, this message translates to:
  /// **'Emby Music'**
  String get sourceEmbyMusic;

  /// No description provided for @sourceLxMusic.
  ///
  /// In en, this message translates to:
  /// **'LX Music'**
  String get sourceLxMusic;

  /// No description provided for @lxSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'LX Music sources'**
  String get lxSourcesTitle;

  /// No description provided for @lxSourcesSupporting.
  ///
  /// In en, this message translates to:
  /// **'Import, enable and order custom LX sources'**
  String get lxSourcesSupporting;

  /// No description provided for @lxSourcesWarning.
  ///
  /// In en, this message translates to:
  /// **'Source scripts are imported by you. The app does not bundle or fetch third-party sources.'**
  String get lxSourcesWarning;

  /// No description provided for @lxImportSource.
  ///
  /// In en, this message translates to:
  /// **'Import source'**
  String get lxImportSource;

  /// No description provided for @lxImportLocalFile.
  ///
  /// In en, this message translates to:
  /// **'Import local file'**
  String get lxImportLocalFile;

  /// No description provided for @lxImportFromUrl.
  ///
  /// In en, this message translates to:
  /// **'Import from URL'**
  String get lxImportFromUrl;

  /// No description provided for @lxImportUrlTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from URL'**
  String get lxImportUrlTitle;

  /// No description provided for @lxImportUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Source script URL'**
  String get lxImportUrlLabel;

  /// No description provided for @lxImportUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com/source.js'**
  String get lxImportUrlHint;

  /// No description provided for @lxSourceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sources imported'**
  String get lxSourceEmpty;

  /// No description provided for @lxSourceEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap import to add a .js source script'**
  String get lxSourceEmptyHint;

  /// No description provided for @lxSourceImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Source imported'**
  String get lxSourceImportSuccess;

  /// No description provided for @lxSourceImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to import source'**
  String get lxSourceImportFailed;

  /// No description provided for @lxSourceRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get lxSourceRetry;

  /// No description provided for @lxSourceLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load sources'**
  String get lxSourceLoadFailed;

  /// No description provided for @lxSourceUninitialized.
  ///
  /// In en, this message translates to:
  /// **'Not initialized'**
  String get lxSourceUninitialized;

  /// No description provided for @lxSourceInitializing.
  ///
  /// In en, this message translates to:
  /// **'Initializing'**
  String get lxSourceInitializing;

  /// No description provided for @lxSourceReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get lxSourceReady;

  /// No description provided for @lxSourceFailed.
  ///
  /// In en, this message translates to:
  /// **'Initialization failed'**
  String get lxSourceFailed;

  /// No description provided for @lxSourcePriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get lxSourcePriority;

  /// No description provided for @lxSourceDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get lxSourceDelete;

  /// No description provided for @lxSourceDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete source?'**
  String get lxSourceDeleteTitle;

  /// No description provided for @lxSourceDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The script and its settings will be removed. This cannot be undone.'**
  String get lxSourceDeleteBody;

  /// No description provided for @lxSourceDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get lxSourceDeleteConfirm;

  /// No description provided for @lxSourceCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get lxSourceCancel;

  /// No description provided for @lxSourceNoCapabilities.
  ///
  /// In en, this message translates to:
  /// **'No capabilities declared'**
  String get lxSourceNoCapabilities;

  /// No description provided for @lxSourceEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get lxSourceEnabled;

  /// No description provided for @lxSourceActive.
  ///
  /// In en, this message translates to:
  /// **'Current source'**
  String get lxSourceActive;

  /// No description provided for @searchSourceLocal.
  ///
  /// In en, this message translates to:
  /// **'Local music'**
  String get searchSourceLocal;

  /// No description provided for @searchBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get searchBack;

  /// No description provided for @searchFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter sources'**
  String get searchFilter;

  /// No description provided for @searchFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get searchFilterAll;

  /// No description provided for @searchFilterSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Subsonic'**
  String get searchFilterSubsonic;

  /// No description provided for @searchFilterLx.
  ///
  /// In en, this message translates to:
  /// **'LX sources'**
  String get searchFilterLx;

  /// No description provided for @playbackFailed.
  ///
  /// In en, this message translates to:
  /// **'Playback failed'**
  String get playbackFailed;

  /// No description provided for @searchLxCurrentSource.
  ///
  /// In en, this message translates to:
  /// **'Current source'**
  String get searchLxCurrentSource;

  /// No description provided for @searchLxFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get searchLxFilter;

  /// No description provided for @playbackRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get playbackRetry;

  /// No description provided for @lxSourceSetActive.
  ///
  /// In en, this message translates to:
  /// **'Set as current source'**
  String get lxSourceSetActive;

  /// No description provided for @lxSourceClearActive.
  ///
  /// In en, this message translates to:
  /// **'Clear current source'**
  String get lxSourceClearActive;

  /// No description provided for @lxSourceDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get lxSourceDisabled;

  /// No description provided for @lxSourceRaisePriority.
  ///
  /// In en, this message translates to:
  /// **'Raise priority'**
  String get lxSourceRaisePriority;

  /// No description provided for @lxSourceLowerPriority.
  ///
  /// In en, this message translates to:
  /// **'Lower priority'**
  String get lxSourceLowerPriority;

  /// No description provided for @lxSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'LX platform search'**
  String get lxSearchTitle;

  /// No description provided for @lxSearchEnableHint.
  ///
  /// In en, this message translates to:
  /// **'Enable an LX source to search'**
  String get lxSearchEnableHint;

  /// No description provided for @lxSearchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No songs found'**
  String get lxSearchNoResults;

  /// No description provided for @lxSearchSourceRequired.
  ///
  /// In en, this message translates to:
  /// **'Import and enable an LX source that supports this platform to play'**
  String get lxSearchSourceRequired;

  /// No description provided for @lxSourcePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the LX source, the first run may take a few seconds…'**
  String get lxSourcePreparing;

  /// No description provided for @lxPlaylistSearchUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Playlist search is not supported on this platform yet. Try another platform.'**
  String get lxPlaylistSearchUnsupported;

  /// No description provided for @lxPlatformNoSource.
  ///
  /// In en, this message translates to:
  /// **'No source'**
  String get lxPlatformNoSource;

  /// No description provided for @lxSearchLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get lxSearchLoadMore;

  /// No description provided for @lxSearchLoadingMore.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get lxSearchLoadingMore;

  /// No description provided for @lxSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'LX platform search failed'**
  String get lxSearchFailed;

  /// No description provided for @lxPlatformKw.
  ///
  /// In en, this message translates to:
  /// **'Kuwo'**
  String get lxPlatformKw;

  /// No description provided for @lxPlatformKg.
  ///
  /// In en, this message translates to:
  /// **'Kugou'**
  String get lxPlatformKg;

  /// No description provided for @lxPlatformTx.
  ///
  /// In en, this message translates to:
  /// **'QQ Music'**
  String get lxPlatformTx;

  /// No description provided for @lxPlatformWy.
  ///
  /// In en, this message translates to:
  /// **'NetEase'**
  String get lxPlatformWy;

  /// No description provided for @lxPlatformMg.
  ///
  /// In en, this message translates to:
  /// **'Migu'**
  String get lxPlatformMg;

  /// No description provided for @statisticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statisticsTitle;

  /// No description provided for @lxDefaultQuality.
  ///
  /// In en, this message translates to:
  /// **'Default quality'**
  String get lxDefaultQuality;

  /// No description provided for @lxQuality128.
  ///
  /// In en, this message translates to:
  /// **'Standard 128k'**
  String get lxQuality128;

  /// No description provided for @lxQuality320.
  ///
  /// In en, this message translates to:
  /// **'High 320k'**
  String get lxQuality320;

  /// No description provided for @lxQualityFlac.
  ///
  /// In en, this message translates to:
  /// **'Lossless FLAC'**
  String get lxQualityFlac;

  /// No description provided for @lxQualityFlac24Bit.
  ///
  /// In en, this message translates to:
  /// **'Hi-Res FLAC 24bit'**
  String get lxQualityFlac24Bit;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @previousTrack.
  ///
  /// In en, this message translates to:
  /// **'Previous track'**
  String get previousTrack;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @nextTrack.
  ///
  /// In en, this message translates to:
  /// **'Next track'**
  String get nextTrack;

  /// No description provided for @musicLibraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your library is empty'**
  String get musicLibraryEmpty;

  /// No description provided for @goToSettingsScan.
  ///
  /// In en, this message translates to:
  /// **'Open settings to choose a music folder and start scanning'**
  String get goToSettingsScan;

  /// No description provided for @nothingPlaying.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get nothingPlaying;

  /// No description provided for @chooseSongToPlay.
  ///
  /// In en, this message translates to:
  /// **'Choose a song from your library to start playing'**
  String get chooseSongToPlay;

  /// No description provided for @nowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now playing'**
  String get nowPlaying;

  /// No description provided for @fullScreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get fullScreen;

  /// No description provided for @exitFullScreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get exitFullScreen;

  /// No description provided for @lyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyrics;

  /// No description provided for @shufflePlayback.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shufflePlayback;

  /// No description provided for @repeatPlayback.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeatPlayback;

  /// No description provided for @addToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get addToPlaylist;

  /// No description provided for @queueButton.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get queueButton;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @queueTitle.
  ///
  /// In en, this message translates to:
  /// **'Play queue'**
  String get queueTitle;

  /// No description provided for @queueCount.
  ///
  /// In en, this message translates to:
  /// **'{count} songs'**
  String queueCount(int count);

  /// No description provided for @closeQueue.
  ///
  /// In en, this message translates to:
  /// **'Close queue'**
  String get closeQueue;

  /// No description provided for @queueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get queueEmpty;

  /// No description provided for @queueEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose songs from your library to start playing'**
  String get queueEmptySubtitle;

  /// No description provided for @addToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get addToQueue;

  /// No description provided for @hideLyrics.
  ///
  /// In en, this message translates to:
  /// **'Hide lyrics'**
  String get hideLyrics;

  /// No description provided for @showLyrics.
  ///
  /// In en, this message translates to:
  /// **'Show lyrics'**
  String get showLyrics;

  /// No description provided for @randomPlay.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get randomPlay;

  /// No description provided for @sortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortLabel;

  /// No description provided for @currentSource.
  ///
  /// In en, this message translates to:
  /// **'Current source: '**
  String get currentSource;

  /// No description provided for @notConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get notConfigured;

  /// No description provided for @exitSelection.
  ///
  /// In en, this message translates to:
  /// **'Exit selection'**
  String get exitSelection;

  /// No description provided for @playNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get playNow;

  /// No description provided for @playNext.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playNext;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addToFavorites;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @closeSort.
  ///
  /// In en, this message translates to:
  /// **'Close sorting'**
  String get closeSort;

  /// No description provided for @noSongs.
  ///
  /// In en, this message translates to:
  /// **'No songs'**
  String get noSongs;

  /// No description provided for @configureSubsonicFirst.
  ///
  /// In en, this message translates to:
  /// **'Configure a Subsonic source first'**
  String get configureSubsonicFirst;

  /// No description provided for @loadRemoteSongsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load remote songs'**
  String get loadRemoteSongsFailed;

  /// No description provided for @noRemoteSongsScan.
  ///
  /// In en, this message translates to:
  /// **'No remote songs yet. Scan your library in Content settings first.'**
  String get noRemoteSongsScan;

  /// No description provided for @sourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This source is not available yet'**
  String get sourceUnavailable;

  /// No description provided for @noPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet'**
  String get noPlaylists;

  /// No description provided for @loadPlaylistsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load playlists'**
  String get loadPlaylistsFailed;

  /// No description provided for @noArtists.
  ///
  /// In en, this message translates to:
  /// **'No artists yet'**
  String get noArtists;

  /// No description provided for @loadArtistsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load artists'**
  String get loadArtistsFailed;

  /// No description provided for @noAlbums.
  ///
  /// In en, this message translates to:
  /// **'No albums yet'**
  String get noAlbums;

  /// No description provided for @loadAlbumsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load albums'**
  String get loadAlbumsFailed;

  /// No description provided for @switchToList.
  ///
  /// In en, this message translates to:
  /// **'Switch to list layout'**
  String get switchToList;

  /// No description provided for @switchToGrid.
  ///
  /// In en, this message translates to:
  /// **'Switch to grid layout'**
  String get switchToGrid;

  /// No description provided for @like.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get like;

  /// No description provided for @releaseDate.
  ///
  /// In en, this message translates to:
  /// **'Released: {year}'**
  String releaseDate(String year);

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @albumSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} songs, {duration}'**
  String albumSummary(String count, String duration);

  /// No description provided for @loadTracksFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load songs'**
  String get loadTracksFailed;

  /// No description provided for @noTracks.
  ///
  /// In en, this message translates to:
  /// **'No songs yet'**
  String get noTracks;

  /// No description provided for @discNumber.
  ///
  /// In en, this message translates to:
  /// **'Disc {number}'**
  String discNumber(int number);

  /// No description provided for @durationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Duration unknown'**
  String get durationUnknown;

  /// No description provided for @totalAlbums.
  ///
  /// In en, this message translates to:
  /// **'{count} albums'**
  String totalAlbums(String count);

  /// No description provided for @topSongs.
  ///
  /// In en, this message translates to:
  /// **'Top songs'**
  String get topSongs;

  /// No description provided for @shufflePlay.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shufflePlay;

  /// No description provided for @publicData.
  ///
  /// In en, this message translates to:
  /// **'Public data'**
  String get publicData;

  /// No description provided for @noArtistBio.
  ///
  /// In en, this message translates to:
  /// **'No artist biography yet'**
  String get noArtistBio;

  /// No description provided for @artistAlbums.
  ///
  /// In en, this message translates to:
  /// **'Artist albums'**
  String get artistAlbums;

  /// No description provided for @artistDetails.
  ///
  /// In en, this message translates to:
  /// **'Artist details'**
  String get artistDetails;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFromFavorites;

  /// No description provided for @favoriteUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update favorite'**
  String get favoriteUpdateFailed;

  /// No description provided for @yearUnknown.
  ///
  /// In en, this message translates to:
  /// **'Year unknown'**
  String get yearUnknown;

  /// No description provided for @approxMinutes.
  ///
  /// In en, this message translates to:
  /// **'About {minutes} min'**
  String approxMinutes(int minutes);

  /// No description provided for @lessThanMinute.
  ///
  /// In en, this message translates to:
  /// **'Less than 1 min'**
  String get lessThanMinute;

  /// No description provided for @serverUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the server URL'**
  String get serverUrlRequired;

  /// No description provided for @serverUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid server URL'**
  String get serverUrlInvalid;

  /// No description provided for @portInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid port'**
  String get portInvalid;

  /// No description provided for @usernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a username'**
  String get usernameRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a password'**
  String get passwordRequired;

  /// No description provided for @connectionSuccess.
  ///
  /// In en, this message translates to:
  /// **'Connection successful: '**
  String get connectionSuccess;

  /// No description provided for @syncFetchingArtists.
  ///
  /// In en, this message translates to:
  /// **'Fetching artists…'**
  String get syncFetchingArtists;

  /// No description provided for @syncAlbumsProgress.
  ///
  /// In en, this message translates to:
  /// **'Fetched {count} albums'**
  String syncAlbumsProgress(int count);

  /// No description provided for @syncFetchingAlbums.
  ///
  /// In en, this message translates to:
  /// **'Fetching albums…'**
  String get syncFetchingAlbums;

  /// No description provided for @syncTracksProgress.
  ///
  /// In en, this message translates to:
  /// **'Fetching tracks {completed}/{total}'**
  String syncTracksProgress(int completed, int total);

  /// No description provided for @syncTracksCount.
  ///
  /// In en, this message translates to:
  /// **'Fetching tracks: {count}'**
  String syncTracksCount(int count);

  /// No description provided for @syncScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get syncScanning;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Scan failed: {error}'**
  String syncFailed(String error);

  /// No description provided for @syncRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again later'**
  String get syncRetry;

  /// No description provided for @syncComplete.
  ///
  /// In en, this message translates to:
  /// **'Scan complete: {count} songs'**
  String syncComplete(int count);

  /// No description provided for @serverUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get serverUrlLabel;

  /// No description provided for @serverUrlSupporting.
  ///
  /// In en, this message translates to:
  /// **'Configured URL'**
  String get serverUrlSupporting;

  /// No description provided for @portLabel.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get portLabel;

  /// No description provided for @portSupporting.
  ///
  /// In en, this message translates to:
  /// **'Port number'**
  String get portSupporting;

  /// No description provided for @usernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usernameLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @testingButton.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get testingButton;

  /// No description provided for @testButton.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get testButton;

  /// No description provided for @scanningButton.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get scanningButton;

  /// No description provided for @scanButton.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scanButton;

  /// No description provided for @scanningSemantics.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get scanningSemantics;

  /// No description provided for @lyricsNotPlayingTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get lyricsNotPlayingTitle;

  /// No description provided for @lyricsNotPlayingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a song from your library to view lyrics'**
  String get lyricsNotPlayingSubtitle;

  /// No description provided for @lyricsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading lyrics'**
  String get lyricsLoading;

  /// No description provided for @lyricsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load lyrics'**
  String get lyricsLoadFailed;

  /// No description provided for @lyricsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No lyrics'**
  String get lyricsEmptyTitle;

  /// No description provided for @lyricsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'No lyrics are available for this track'**
  String get lyricsEmptySubtitle;

  /// No description provided for @notificationChannelName.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get notificationChannelName;

  /// No description provided for @notificationChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Laetibeat playback controls'**
  String get notificationChannelDescription;

  /// No description provided for @searchSource.
  ///
  /// In en, this message translates to:
  /// **'Search source'**
  String get searchSource;

  /// No description provided for @searchSourceSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Subsonic'**
  String get searchSourceSubsonic;

  /// No description provided for @searchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Search songs, artists, and albums'**
  String get searchPrompt;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get searchNoResults;

  /// No description provided for @searchNoPlaylistResults.
  ///
  /// In en, this message translates to:
  /// **'No playlists found'**
  String get searchNoPlaylistResults;

  /// No description provided for @searchNoAlbumResults.
  ///
  /// In en, this message translates to:
  /// **'No albums found'**
  String get searchNoAlbumResults;

  /// No description provided for @searchNoArtistResults.
  ///
  /// In en, this message translates to:
  /// **'No artists found'**
  String get searchNoArtistResults;

  /// No description provided for @searchConfigureSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Configure a Subsonic source first'**
  String get searchConfigureSubsonic;

  /// No description provided for @searchLocalLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading local library…'**
  String get searchLocalLoading;

  /// No description provided for @searchRemoteLoading.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get searchRemoteLoading;

  /// No description provided for @searchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed'**
  String get searchFailed;

  /// No description provided for @homeGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeGreetingMorning;

  /// No description provided for @homeGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeGreetingAfternoon;

  /// No description provided for @homeGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeGreetingEvening;

  /// No description provided for @shuffleRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Shuffle recommendations'**
  String get shuffleRecommendations;

  /// No description provided for @refreshRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Refresh recommendations'**
  String get refreshRecommendations;

  /// No description provided for @recommendedQueueSource.
  ///
  /// In en, this message translates to:
  /// **'Recommended for you'**
  String get recommendedQueueSource;

  /// No description provided for @homeRecommendationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s recommendation for you'**
  String get homeRecommendationSubtitle;

  /// No description provided for @homeGreetingQuestion.
  ///
  /// In en, this message translates to:
  /// **'What would you like to listen to?'**
  String get homeGreetingQuestion;

  /// No description provided for @homeGreetingWithName.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String homeGreetingWithName(String greeting, String name);

  /// No description provided for @searchRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecentTitle;

  /// No description provided for @searchRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recent searches'**
  String get searchRecentEmpty;

  /// No description provided for @searchRecentClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get searchRecentClear;

  /// No description provided for @searchRemoteNotSynced.
  ///
  /// In en, this message translates to:
  /// **'Remote library is not synced yet'**
  String get searchRemoteNotSynced;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
