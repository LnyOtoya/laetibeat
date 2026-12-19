// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Laetibeat';

  @override
  String get homeTitle => 'Home';

  @override
  String get libraryTitle => 'Library';

  @override
  String get searchTitle => 'Search';

  @override
  String get navHome => 'Home';

  @override
  String get navLibrary => 'Library';

  @override
  String get navDiscover => 'Discover';

  @override
  String get discoverSubtitle => 'Explore new music';

  @override
  String get discoverEmptyTitle => 'Discovery is coming soon';

  @override
  String get discoverEmptyMessage =>
      'Recommendations, charts, and fresh finds will appear here';

  @override
  String get navSearch => 'Search';

  @override
  String get searchHint => 'Search music';

  @override
  String get switchSearchSource => 'Switch search source';

  @override
  String get actionMusicSources => 'Music sources';

  @override
  String get actionStatistics => 'Statistics';

  @override
  String get actionSettings => 'Settings';

  @override
  String get librarySongs => 'Songs';

  @override
  String get libraryPlaylists => 'Playlists';

  @override
  String get libraryArtists => 'Artists';

  @override
  String get libraryAlbums => 'Albums';

  @override
  String get libraryPodcasts => 'Podcasts';

  @override
  String get libraryAllSongs => 'All songs';

  @override
  String get libraryBrowse => 'Browse';

  @override
  String get librarySourceAll => 'All';

  @override
  String get librarySourceLocal => 'Local';

  @override
  String get librarySourceLx => 'LX';

  @override
  String get libraryNoSources => 'No music sources configured';

  @override
  String librarySongsCount(int count) {
    return '$count songs';
  }

  @override
  String libraryAlbumsCount(int count) {
    return '$count albums';
  }

  @override
  String libraryArtistsCount(int count) {
    return '$count artists';
  }

  @override
  String libraryPlaylistsCount(int count) {
    return '$count playlists';
  }

  @override
  String get playlistNew => 'New playlist';

  @override
  String get playlistSubscribe => 'Subscribe';

  @override
  String get playlistSubscribed => 'Subscribed';

  @override
  String get playlistSync => 'Sync';

  @override
  String get playlistSyncConfirm =>
      'Syncing will overwrite local changes with the latest platform content. Continue?';

  @override
  String get playlistSyncSuccess => 'Sync complete';

  @override
  String get playlistSubscribeSuccess => 'Subscribed';

  @override
  String get playlistName => 'Playlist name';

  @override
  String get playlistRename => 'Rename playlist';

  @override
  String get playlistDelete => 'Delete playlist';

  @override
  String playlistDeleteConfirm(String name) {
    return 'Delete playlist \"$name\"?';
  }

  @override
  String get playlistEmpty => 'No playlists';

  @override
  String get playlistEmptySubtitle =>
      'Create a playlist to start organizing your music';

  @override
  String get playlistChooseSource => 'Choose playlist type';

  @override
  String get playlistCreateLocal => 'Local playlist';

  @override
  String get playlistCreateSubsonic => 'Subsonic playlist';

  @override
  String get playlistRemoveTrack => 'Remove from playlist';

  @override
  String get playlistAddTracks => 'Add songs';

  @override
  String get playlistNoTracks => 'This playlist has no songs';

  @override
  String get playlistAlreadyContains => 'Song is already in the playlist';

  @override
  String playlistAddedCount(int count) {
    return 'Added $count songs';
  }

  @override
  String get actionSave => 'Save';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionRename => 'Rename';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get displayGroup => 'Display';

  @override
  String get highRefreshRate => 'High refresh rate';

  @override
  String get highRefreshRateSupporting =>
      'Request the device\'s highest refresh rate; system power and thermal policies may still lower it';

  @override
  String get songSource => 'Song source';

  @override
  String get songSourceSupporting =>
      'Choose the default source filter for song lists';

  @override
  String get songSort => 'Song sorting';

  @override
  String get songSortSupporting => 'Choose the default song sorting method';

  @override
  String get language => 'Language';

  @override
  String get languageSupporting => 'Choose the app display language';

  @override
  String get languageDialogTitle => 'Language';

  @override
  String get appThemeTitle => 'App theme';

  @override
  String get appThemeSupporting =>
      'Switch between light and dark, or follow the system default';

  @override
  String get skinSettingsTitle => 'Interface theme';

  @override
  String get skinExpressive => 'Material 3 Expressive';

  @override
  String get skinExpressiveSupporting => 'Default theme';

  @override
  String get skinSpotify => 'Spotify';

  @override
  String get skinSpotifySupporting => 'Preview theme';

  @override
  String get colorPaletteGroup => 'Color';

  @override
  String get colorPaletteStyle => 'Palette style';

  @override
  String get colorPaletteStyleDialogTitle => 'Palette style';

  @override
  String get colorPaletteSystem => 'Follow system (default)';

  @override
  String get colorPaletteTonalSpot => 'Tonal Spot';

  @override
  String get colorPaletteFidelity => 'Fidelity';

  @override
  String get colorPaletteContent => 'Content';

  @override
  String get colorPaletteVibrant => 'Vibrant';

  @override
  String get colorPaletteExpressive => 'Expressive';

  @override
  String get colorPaletteNeutral => 'Neutral';

  @override
  String get colorPaletteMonochrome => 'Monochrome';

  @override
  String get colorPaletteRainbow => 'Rainbow';

  @override
  String get colorPaletteFruitSalad => 'Fruit Salad';

  @override
  String get colorSource => 'Color source';

  @override
  String get colorSourceDialogTitle => 'Color source';

  @override
  String get colorSourceSystem => 'System colors';

  @override
  String get colorSourceAlbumArt => 'Album artwork';

  @override
  String get themeIntensity => 'Theme intensity';

  @override
  String get themeIntensityDialogTitle => 'Theme intensity';

  @override
  String get themeIntensityStandard => 'Standard';

  @override
  String get themeIntensityMedium => 'Medium';

  @override
  String get themeIntensityVivid => 'Vivid';

  @override
  String get amoledTheme => 'AMOLED dark';

  @override
  String get amoledThemeSupporting => 'Use pure black surfaces in dark mode';

  @override
  String get coverShape => 'Cover shape';

  @override
  String get searchCoverShape => 'Search cover shape';

  @override
  String get searchCoverShapeSupporting =>
      'M3E shape used by song covers in search results';

  @override
  String get coverShapeSupporting =>
      'Choose the shape used for the now playing cover';

  @override
  String get coverShapeDialogTitle => 'Cover shape';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'Follow system';

  @override
  String get languageSystem => 'Follow system';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGroupInterface => 'Interface';

  @override
  String get settingsGroupPlayerContent => 'Player & content';

  @override
  String get settingsGroupPersonalization => 'Personalization';

  @override
  String get settingsGroupPlayback => 'Playback';

  @override
  String get settingsGroupDataAccounts => 'Data & accounts';

  @override
  String get settingsGroupSystemAbout => 'System & about';

  @override
  String get settingsGroupSystem => 'System';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsAppearanceSupporting => 'Theme, language and artwork';

  @override
  String get settingsPlaybackAudio => 'Playback & audio';

  @override
  String get settingsPlaybackAudioSupporting => 'Equalizer and fade controls';

  @override
  String get settingsContent => 'Library & lyrics';

  @override
  String get settingsContentSupporting =>
      'Local library, lyrics, and list/search preferences';

  @override
  String get settingsSourcesAccounts => 'Sources & accounts';

  @override
  String get settingsSourcesAccountsSupporting =>
      'Switch sources, sign in and manage services';

  @override
  String get settingsStorage => 'Storage & cache';

  @override
  String get cacheCurrent => 'Current cache';

  @override
  String get cacheLocalLabel => 'Local cache';

  @override
  String get cacheSubsonicLabel => 'Subsonic cache';

  @override
  String get cacheLxLabel => 'LX cache';

  @override
  String get cacheUnlimited => 'Unlimited';

  @override
  String get cacheClean => 'Clear cache';

  @override
  String get cacheRescan => 'Rescan';

  @override
  String cacheClearFailed(String error) {
    return 'Clear failed: $error';
  }

  @override
  String get cacheManagement => 'Cache management';

  @override
  String get cacheOverview => 'Cache overview';

  @override
  String get cacheUsed => 'Used';

  @override
  String get cacheTotal => 'Total';

  @override
  String get cacheFreeSpace => 'Free up space';

  @override
  String get cacheTotalSize => 'Total cache size';

  @override
  String get cacheLyrics => 'Lyrics cache';

  @override
  String get cacheCovers => 'Cover cache';

  @override
  String get cacheOther => 'Other cache';

  @override
  String get clearAllCaches => 'Clear all caches';

  @override
  String get cacheLocal => 'Local';

  @override
  String get cacheSubsonic => 'Subsonic';

  @override
  String get cacheLx => 'LX';

  @override
  String get cacheOnline => 'Online API cache';

  @override
  String cacheOnlineLimit(int mb) {
    return 'Up to $mb MB per source';
  }

  @override
  String cacheOnlineFiles(int count) {
    return '$count cached responses';
  }

  @override
  String get clearOnlineCache => 'Clear online cache';

  @override
  String get cacheNetease => 'NetEase';

  @override
  String get cacheLimit => 'Cache limit';

  @override
  String get clearGroupCache => 'Clear group cache';

  @override
  String get cacheCleared => 'Cache cleared';

  @override
  String get cacheScanFailed => 'Failed to read cache information';

  @override
  String get settingsStorageSupporting => 'Cache management';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAboutSupporting => 'Current version';

  @override
  String get searchLyrics => 'Search lyrics';

  @override
  String get lyricsSearchTitleLabel => 'Song title';

  @override
  String get lyricsSearchArtistLabel => 'Artist';

  @override
  String get lyricsSearchCancel => 'Cancel';

  @override
  String get lyricsSearchConfirm => 'Confirm';

  @override
  String get lyricsSearchNoResults => 'No lyrics found';

  @override
  String get lyricsSearchFailed => 'Failed to search lyrics';

  @override
  String get lyricsSearchShowMore => 'Show more';

  @override
  String get lyricsSearchCollapse => 'Collapse';

  @override
  String get lyricsHasTranslation => 'Translation';

  @override
  String get lyricsSyncWord => 'Word';

  @override
  String get lyricsSyncLine => 'Line';

  @override
  String get lyricsSyncStatic => 'Static';

  @override
  String get shufflePlaying => 'Shuffle playing';

  @override
  String get equalizer => 'Equalizer';

  @override
  String get equalizerEnabled => 'Enable equalizer';

  @override
  String get equalizerSupporting =>
      'Adjust 10 bands; swipe left or right for more';

  @override
  String get equalizerReset => 'Reset equalizer';

  @override
  String get equalizerPresets => 'Equalizer presets';

  @override
  String get equalizerPresetFlat => 'Flat';

  @override
  String get equalizerPresetBassBoost => 'Bass Boost';

  @override
  String get equalizerPresetVocal => 'Vocal';

  @override
  String get equalizerPresetTrebleBoost => 'Treble Boost';

  @override
  String get mseb => 'MSEB';

  @override
  String get msebEnabled => 'Enable MSEB';

  @override
  String get msebSupporting =>
      'Parametric tone controls inspired by MageSound 8-Ball';

  @override
  String get msebExclusiveHint =>
      'MSEB and the 10-band equalizer are mutually exclusive';

  @override
  String get msebReset => 'Reset MSEB';

  @override
  String get msebPresets => 'MSEB presets';

  @override
  String get msebPresetFlat => 'Flat';

  @override
  String get msebPresetVocal => 'Vocal';

  @override
  String get msebPresetWarm => 'Warm';

  @override
  String get msebPresetBright => 'Bright';

  @override
  String get msebBandTemperature => 'Temperature';

  @override
  String get msebBandBassExtension => 'Bass ext.';

  @override
  String get msebBandBassTexture => 'Bass texture';

  @override
  String get msebBandNoteThickness => 'Thickness';

  @override
  String get msebBandVocals => 'Vocals';

  @override
  String get msebBandFemaleOvertones => 'Overtones';

  @override
  String get msebBandSibilanceLf => 'Sibilance L';

  @override
  String get msebBandSibilanceHf => 'Sibilance H';

  @override
  String get msebBandImpulseResponse => 'Impulse';

  @override
  String get msebBandAir => 'Air';

  @override
  String get loudnessNormalization => 'Loudness normalization';

  @override
  String get loudnessMode => 'Loudness mode';

  @override
  String get loudnessSupporting =>
      'ReplayGain uses file tags; dynamic loudness works for untagged and online audio';

  @override
  String get loudnessModeOff => 'Off';

  @override
  String get loudnessModeTrack => 'Per track';

  @override
  String get loudnessModeAlbum => 'Per album';

  @override
  String get loudnessModeDynamic => 'Dynamic';

  @override
  String get loudnessPreamp => 'Preamp';

  @override
  String get loudnessFallback => 'Fallback gain';

  @override
  String get loudnessTarget => 'Target loudness';

  @override
  String get bassEnhancement => 'Bass enhancement';

  @override
  String get bassEnhancementEnabled => 'Enable bass enhancement';

  @override
  String get bassEnhancementSupporting =>
      'Create perceived low-end extension with virtual bass';

  @override
  String get bassEnhancementIntensity => 'Bass intensity';

  @override
  String get dynamicsControl => 'Dynamics & distortion control';

  @override
  String get compressor => 'Compressor';

  @override
  String get compressorSupporting =>
      'Reduce dynamic range and keep quiet details audible';

  @override
  String get compressorThreshold => 'Threshold';

  @override
  String get compressorRatio => 'Ratio';

  @override
  String get limiter => 'Limiter';

  @override
  String get limiterSupporting =>
      'Prevent clipping and distortion at the output';

  @override
  String get limiterCeiling => 'Output ceiling';

  @override
  String get spatialAudio => 'Spatial audio';

  @override
  String get spatialExclusiveHint =>
      'Stereo widening, spatial ambience, and surround are mutually exclusive';

  @override
  String get stereoWiden => 'Stereo widening';

  @override
  String get stereoWidenSupporting =>
      'Increase the difference between left and right channels';

  @override
  String get stereoWidenIntensity => 'Widening intensity';

  @override
  String get spatialAmbience => 'Spatial ambience';

  @override
  String get spatialAmbienceSupporting =>
      'Add a subtle room-like sense of space with early reflections';

  @override
  String get spatialAmbienceIntensity => 'Ambience intensity';

  @override
  String get surroundSound => 'Surround sound';

  @override
  String get surroundSupporting => 'Upmix stereo audio to 5.1 surround';

  @override
  String get surroundIntensity => 'Surround intensity';

  @override
  String get audioProcessing => 'Audio processing';

  @override
  String get audioOutput => 'Audio output';

  @override
  String get audioOutputSystemDefault => 'Use the system default output device';

  @override
  String get fadeInOut => 'Fade in/out';

  @override
  String get fadeInOutSupporting =>
      'Fade out near the end and fade in when a track starts';

  @override
  String get fadeInOutToggleSupporting =>
      'Smoothly adjust volume when changing tracks or pausing';

  @override
  String get fadeIn => 'Fade in';

  @override
  String get fadeOut => 'Fade out';

  @override
  String get gaplessPlayback => 'Gapless playback';

  @override
  String get gaplessPlaybackSupporting =>
      'Play adjacent tracks without silence and preload the next track';

  @override
  String get lyricsGroup => 'Lyrics';

  @override
  String get lyricsSource => 'Lyrics source';

  @override
  String get lyricsSourceSupporting =>
      'Choose which lyrics sources are enabled';

  @override
  String get lyricsSourceTags => 'Lyrics tags';

  @override
  String get lyricsSourceTagsIncludingServer =>
      'Lyrics tags (including server default)';

  @override
  String get lyricsSourceLrclib => 'LRCLIB';

  @override
  String get lyricsSourceLiriqo => 'LiriQo';

  @override
  String get closeLyricsPriority => 'Close lyrics source priority';

  @override
  String get lyricsPriorityHint => 'Long-press and drag to reorder';

  @override
  String get lyricsReorderHandle => 'Drag to reorder lyrics sources';

  @override
  String get lyricsPriority => 'Lyrics source priority';

  @override
  String get lyricsPrioritySupporting => 'Reorder lyrics sources by preference';

  @override
  String get lyricsDisplayMode => 'Lyrics display';

  @override
  String get lyricsDisplayOriginalOnly => 'Original only';

  @override
  String get lyricsDisplayTranslationOnly => 'Translation only';

  @override
  String get lyricsDisplayOriginalTranslation => 'Original + translation';

  @override
  String get lyricsDisplayOriginalRomanization => 'Original + romanization';

  @override
  String get lyricsDisplayTranslationRomanization =>
      'Translation + romanization';

  @override
  String get syncScanGroup => 'Sync & scan';

  @override
  String get chooseLocalLibrary => 'Choose local library';

  @override
  String get chooseLocalLibrarySupporting =>
      'Choose the folder that contains your music';

  @override
  String get chooseLibrary => 'Choose library';

  @override
  String get syncDatabase => 'Sync database';

  @override
  String get downloadDirectory => 'Download folder';

  @override
  String get downloadDirectorySupporting =>
      'Choose where downloaded songs are saved';

  @override
  String get downloadDirectoryNotSelected => 'Not selected';

  @override
  String get downloadDirectoryOutsideLibrary =>
      'This folder is outside the current music library';

  @override
  String get musicSourcesTitle => 'Music sources';

  @override
  String get openSubsonicDescription =>
      'Connect to an OpenSubsonic-compatible server, such as Navidrome.';

  @override
  String get notAvailable => 'Not available yet';

  @override
  String get sourceJellyfin => 'Jellyfin';

  @override
  String get sourceEmbyMusic => 'Emby Music';

  @override
  String get sourceLxMusic => 'LX Music';

  @override
  String get lxSourcesTitle => 'LX Music sources';

  @override
  String get lxSourcesSupporting =>
      'Import, enable and order custom LX sources';

  @override
  String get lxSourcesWarning =>
      'Source scripts are imported by you. The app does not bundle or fetch third-party sources.';

  @override
  String get lxImportSource => 'Import source';

  @override
  String get lxImportLocalFile => 'Import local file';

  @override
  String get lxImportFromUrl => 'Import from URL';

  @override
  String get lxImportUrlTitle => 'Import from URL';

  @override
  String get lxImportUrlLabel => 'Source script URL';

  @override
  String get lxImportUrlHint => 'https://example.com/source.js';

  @override
  String get lxSourceEmpty => 'No sources imported';

  @override
  String get lxSourceEmptyHint => 'Tap import to add a .js source script';

  @override
  String get lxSourceImportSuccess => 'Source imported';

  @override
  String get lxSourceImportFailed => 'Failed to import source';

  @override
  String get lxSourceRetry => 'Retry';

  @override
  String get lxSourceLoadFailed => 'Failed to load sources';

  @override
  String get lxSourceUninitialized => 'Not initialized';

  @override
  String get lxSourceInitializing => 'Initializing';

  @override
  String get lxSourceReady => 'Ready';

  @override
  String get lxSourceFailed => 'Initialization failed';

  @override
  String get lxSourcePriority => 'Priority';

  @override
  String get lxSourceDelete => 'Delete';

  @override
  String get lxSourceDeleteTitle => 'Delete source?';

  @override
  String get lxSourceDeleteBody =>
      'The script and its settings will be removed. This cannot be undone.';

  @override
  String get lxSourceDeleteConfirm => 'Delete';

  @override
  String get lxSourceCancel => 'Cancel';

  @override
  String get lxSourceNoCapabilities => 'No capabilities declared';

  @override
  String get lxSourceEnabled => 'Enabled';

  @override
  String get lxSourceActive => 'Current source';

  @override
  String get searchSourceLocal => 'Local music';

  @override
  String get searchBack => 'Back';

  @override
  String get searchFilter => 'Filter sources';

  @override
  String get searchFilterAll => 'All sources';

  @override
  String get searchFilterSubsonic => 'Subsonic';

  @override
  String get searchFilterLx => 'LX sources';

  @override
  String get playbackFailed => 'Playback failed';

  @override
  String get searchLxCurrentSource => 'Current source';

  @override
  String get searchLxFilter => 'Filter';

  @override
  String get playbackRetry => 'Retry';

  @override
  String get lxSourceSetActive => 'Set as current source';

  @override
  String get lxSourceClearActive => 'Clear current source';

  @override
  String get lxSourceDisabled => 'Disabled';

  @override
  String get lxSourceRaisePriority => 'Raise priority';

  @override
  String get lxSourceLowerPriority => 'Lower priority';

  @override
  String get lxSearchTitle => 'LX platform search';

  @override
  String get lxSearchEnableHint => 'Enable an LX source to search';

  @override
  String get lxSearchNoResults => 'No songs found';

  @override
  String get lxSearchSourceRequired =>
      'Import and enable an LX source that supports this platform to play';

  @override
  String get lxSourcePreparing =>
      'Preparing the LX source, the first run may take a few seconds…';

  @override
  String get lxPlaylistSearchUnsupported =>
      'Playlist search is not supported on this platform yet. Try another platform.';

  @override
  String get lxPlatformNoSource => 'No source';

  @override
  String get lxSearchLoadMore => 'Load more';

  @override
  String get lxSearchLoadingMore => 'Loading…';

  @override
  String get lxSearchFailed => 'LX platform search failed';

  @override
  String get lxPlatformKw => 'Kuwo';

  @override
  String get lxPlatformKg => 'Kugou';

  @override
  String get lxPlatformTx => 'QQ Music';

  @override
  String get lxPlatformWy => 'NetEase';

  @override
  String get lxPlatformMg => 'Migu';

  @override
  String get statisticsTitle => 'Statistics';

  @override
  String get lxDefaultQuality => 'Default quality';

  @override
  String get lxQuality128 => 'Standard 128k';

  @override
  String get lxQuality320 => 'High 320k';

  @override
  String get lxQualityFlac => 'Lossless FLAC';

  @override
  String get lxQualityFlac24Bit => 'Hi-Res FLAC 24bit';

  @override
  String get commonBack => 'Back';

  @override
  String get previousTrack => 'Previous track';

  @override
  String get pause => 'Pause';

  @override
  String get play => 'Play';

  @override
  String get nextTrack => 'Next track';

  @override
  String get musicLibraryEmpty => 'Your library is empty';

  @override
  String get goToSettingsScan =>
      'Open settings to choose a music folder and start scanning';

  @override
  String get nothingPlaying => 'Nothing playing';

  @override
  String get chooseSongToPlay =>
      'Choose a song from your library to start playing';

  @override
  String get nowPlaying => 'Now playing';

  @override
  String get fullScreen => 'Full screen';

  @override
  String get exitFullScreen => 'Exit full screen';

  @override
  String get lyrics => 'Lyrics';

  @override
  String get shufflePlayback => 'Shuffle';

  @override
  String get repeatPlayback => 'Repeat';

  @override
  String get addToPlaylist => 'Add to playlist';

  @override
  String get queueButton => 'Queue';

  @override
  String get more => 'More';

  @override
  String get queueTitle => 'Play queue';

  @override
  String queueCount(int count) {
    return '$count songs';
  }

  @override
  String get closeQueue => 'Close queue';

  @override
  String get queueEmpty => 'Queue is empty';

  @override
  String get queueEmptySubtitle =>
      'Choose songs from your library to start playing';

  @override
  String get addToQueue => 'Add to queue';

  @override
  String get hideLyrics => 'Hide lyrics';

  @override
  String get showLyrics => 'Show lyrics';

  @override
  String get randomPlay => 'Shuffle';

  @override
  String get sortLabel => 'Sort';

  @override
  String get currentSource => 'Current source: ';

  @override
  String get notConfigured => 'Not configured';

  @override
  String get exitSelection => 'Exit selection';

  @override
  String get playNow => 'Play now';

  @override
  String get playNext => 'Play next';

  @override
  String get addToFavorites => 'Add to favorites';

  @override
  String get sortBy => 'Sort by';

  @override
  String get closeSort => 'Close sorting';

  @override
  String get noSongs => 'No songs';

  @override
  String get configureSubsonicFirst => 'Configure a Subsonic source first';

  @override
  String get loadRemoteSongsFailed => 'Failed to load remote songs';

  @override
  String get noRemoteSongsScan =>
      'No remote songs yet. Scan your library in Content settings first.';

  @override
  String get sourceUnavailable => 'This source is not available yet';

  @override
  String get noPlaylists => 'No playlists yet';

  @override
  String get loadPlaylistsFailed => 'Failed to load playlists';

  @override
  String get noArtists => 'No artists yet';

  @override
  String get loadArtistsFailed => 'Failed to load artists';

  @override
  String get noAlbums => 'No albums yet';

  @override
  String get loadAlbumsFailed => 'Failed to load albums';

  @override
  String get switchToList => 'Switch to list layout';

  @override
  String get switchToGrid => 'Switch to grid layout';

  @override
  String get like => 'Like';

  @override
  String releaseDate(String year) {
    return 'Released: $year';
  }

  @override
  String get unknown => 'Unknown';

  @override
  String albumSummary(String count, String duration) {
    return '$count songs, $duration';
  }

  @override
  String get loadTracksFailed => 'Failed to load songs';

  @override
  String get noTracks => 'No songs yet';

  @override
  String discNumber(int number) {
    return 'Disc $number';
  }

  @override
  String get durationUnknown => 'Duration unknown';

  @override
  String totalAlbums(String count) {
    return '$count albums';
  }

  @override
  String get topSongs => 'Top songs';

  @override
  String get shufflePlay => 'Shuffle';

  @override
  String get publicData => 'Public data';

  @override
  String get noArtistBio => 'No artist biography yet';

  @override
  String get artistAlbums => 'Artist albums';

  @override
  String get artistDetails => 'Artist details';

  @override
  String get removeFromFavorites => 'Remove from favorites';

  @override
  String get favoriteUpdateFailed => 'Failed to update favorite';

  @override
  String get yearUnknown => 'Year unknown';

  @override
  String approxMinutes(int minutes) {
    return 'About $minutes min';
  }

  @override
  String get lessThanMinute => 'Less than 1 min';

  @override
  String get serverUrlRequired => 'Enter the server URL';

  @override
  String get serverUrlInvalid => 'Enter a valid server URL';

  @override
  String get portInvalid => 'Enter a valid port';

  @override
  String get usernameRequired => 'Enter a username';

  @override
  String get passwordRequired => 'Enter a password';

  @override
  String get connectionSuccess => 'Connection successful: ';

  @override
  String get syncFetchingArtists => 'Fetching artists…';

  @override
  String syncAlbumsProgress(int count) {
    return 'Fetched $count albums';
  }

  @override
  String get syncFetchingAlbums => 'Fetching albums…';

  @override
  String syncTracksProgress(int completed, int total) {
    return 'Fetching tracks $completed/$total';
  }

  @override
  String syncTracksCount(int count) {
    return 'Fetching tracks: $count';
  }

  @override
  String get syncScanning => 'Scanning…';

  @override
  String syncFailed(String error) {
    return 'Scan failed: $error';
  }

  @override
  String get syncRetry => 'Try again later';

  @override
  String syncComplete(int count) {
    return 'Scan complete: $count songs';
  }

  @override
  String get serverUrlLabel => 'Server URL';

  @override
  String get serverUrlSupporting => 'Configured URL';

  @override
  String get portLabel => 'Port';

  @override
  String get portSupporting => 'Port number';

  @override
  String get usernameLabel => 'Username';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get testingButton => 'Testing…';

  @override
  String get testButton => 'Test';

  @override
  String get scanningButton => 'Scanning…';

  @override
  String get scanButton => 'Scan';

  @override
  String get scanningSemantics => 'Scanning';

  @override
  String get lyricsNotPlayingTitle => 'Nothing playing';

  @override
  String get lyricsNotPlayingSubtitle =>
      'Choose a song from your library to view lyrics';

  @override
  String get lyricsLoading => 'Loading lyrics';

  @override
  String get lyricsLoadFailed => 'Failed to load lyrics';

  @override
  String get lyricsEmptyTitle => 'No lyrics';

  @override
  String get lyricsEmptySubtitle => 'No lyrics are available for this track';

  @override
  String get notificationChannelName => 'Playback';

  @override
  String get notificationChannelDescription => 'Laetibeat playback controls';

  @override
  String get searchSource => 'Search source';

  @override
  String get searchSourceSubsonic => 'Subsonic';

  @override
  String get searchPrompt => 'Search songs, artists, and albums';

  @override
  String get searchNoResults => 'No results found';

  @override
  String get searchNoPlaylistResults => 'No playlists found';

  @override
  String get searchNoAlbumResults => 'No albums found';

  @override
  String get searchNoArtistResults => 'No artists found';

  @override
  String get searchConfigureSubsonic => 'Configure a Subsonic source first';

  @override
  String get searchLocalLoading => 'Loading local library…';

  @override
  String get searchRemoteLoading => 'Searching…';

  @override
  String get searchFailed => 'Search failed';

  @override
  String get homeGreetingMorning => 'Good morning';

  @override
  String get homeGreetingAfternoon => 'Good afternoon';

  @override
  String get homeGreetingEvening => 'Good evening';

  @override
  String get shuffleRecommendations => 'Shuffle recommendations';

  @override
  String get refreshRecommendations => 'Refresh recommendations';

  @override
  String get recommendedQueueSource => 'Recommended for you';

  @override
  String get homeRecommendationSubtitle => 'Today\'s recommendation for you';

  @override
  String get homeGreetingQuestion => 'What would you like to listen to?';

  @override
  String homeGreetingWithName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get searchRecentTitle => 'Recent searches';

  @override
  String get searchRecentEmpty => 'No recent searches';

  @override
  String get searchRecentClear => 'Clear';

  @override
  String get searchRemoteNotSynced => 'Remote library is not synced yet';
}
