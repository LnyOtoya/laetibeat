// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Laetibeat';

  @override
  String get homeTitle => '首页';

  @override
  String get libraryTitle => '媒体库';

  @override
  String get searchTitle => '搜索';

  @override
  String get navHome => '首页';

  @override
  String get navLibrary => '媒体库';

  @override
  String get navDiscover => '发现';

  @override
  String get discoverSubtitle => '探索新的音乐';

  @override
  String get discoverEmptyTitle => '发现内容准备中';

  @override
  String get discoverEmptyMessage => '推荐、榜单和新鲜内容将在这里显示';

  @override
  String get navSearch => '搜索';

  @override
  String get searchHint => '搜索音乐';

  @override
  String get switchSearchSource => '切换搜索源';

  @override
  String get actionMusicSources => '音乐源配置';

  @override
  String get actionStatistics => '统计';

  @override
  String get actionSettings => '设置';

  @override
  String get librarySongs => '歌曲';

  @override
  String get libraryPlaylists => '歌单';

  @override
  String get libraryArtists => '艺术家';

  @override
  String get libraryAlbums => '专辑';

  @override
  String get libraryPodcasts => '播客';

  @override
  String get libraryAllSongs => '全部歌曲';

  @override
  String get libraryBrowse => '浏览';

  @override
  String get librarySourceAll => '全部';

  @override
  String get librarySourceLocal => '本地';

  @override
  String get librarySourceLx => '洛雪';

  @override
  String get libraryNoSources => '尚未配置音乐源';

  @override
  String librarySongsCount(int count) {
    return '$count 首';
  }

  @override
  String libraryAlbumsCount(int count) {
    return '$count 张';
  }

  @override
  String libraryArtistsCount(int count) {
    return '$count 位';
  }

  @override
  String libraryPlaylistsCount(int count) {
    return '$count 个';
  }

  @override
  String get playlistNew => '新建歌单';

  @override
  String get playlistSubscribe => '订阅';

  @override
  String get playlistSubscribed => '已订阅';

  @override
  String get playlistSync => '同步';

  @override
  String get playlistSyncConfirm => '同步会用平台最新内容覆盖本地修改，是否继续？';

  @override
  String get playlistSyncSuccess => '同步完成';

  @override
  String get playlistSubscribeSuccess => '订阅成功';

  @override
  String get playlistName => '歌单名';

  @override
  String get playlistRename => '重命名歌单';

  @override
  String get playlistDelete => '删除歌单';

  @override
  String playlistDeleteConfirm(String name) {
    return '确定删除歌单“$name”？';
  }

  @override
  String get playlistEmpty => '暂无歌单';

  @override
  String get playlistEmptySubtitle => '新建一个歌单开始整理音乐';

  @override
  String get playlistChooseSource => '选择歌单类型';

  @override
  String get playlistCreateLocal => '本地歌单';

  @override
  String get playlistCreateSubsonic => 'Subsonic 歌单';

  @override
  String get playlistRemoveTrack => '从歌单移除';

  @override
  String get playlistAddTracks => '添加歌曲';

  @override
  String get playlistNoTracks => '歌单还没有歌曲';

  @override
  String get playlistAlreadyContains => '歌曲已在歌单中';

  @override
  String playlistAddedCount(int count) {
    return '已添加 $count 首';
  }

  @override
  String get actionSave => '保存';

  @override
  String get actionCancel => '取消';

  @override
  String get actionDelete => '删除';

  @override
  String get actionRename => '重命名';

  @override
  String get appearanceTitle => '外观';

  @override
  String get displayGroup => '显示';

  @override
  String get highRefreshRate => '强制高刷新率';

  @override
  String get highRefreshRateSupporting => '请求设备支持的最高刷新率；系统省电和温控策略仍可能降低';

  @override
  String get songSource => '歌曲来源';

  @override
  String get songSourceSupporting => '选择歌曲列表默认使用的来源筛选';

  @override
  String get songSort => '歌曲排序';

  @override
  String get songSortSupporting => '选择默认的歌曲排序方式';

  @override
  String get language => '语言';

  @override
  String get languageSupporting => '选择应用显示语言';

  @override
  String get languageDialogTitle => '语言';

  @override
  String get appThemeTitle => '应用主题';

  @override
  String get appThemeSupporting => '浅色、深色之间切换，或者跟随系统默认';

  @override
  String get skinSettingsTitle => '界面主题';

  @override
  String get skinExpressive => 'Material 3 Expressive';

  @override
  String get skinExpressiveSupporting => '默认主题';

  @override
  String get skinSpotify => 'Spotify';

  @override
  String get skinSpotifySupporting => '预览主题';

  @override
  String get colorPaletteGroup => '配色';

  @override
  String get colorPaletteStyle => '调色板样式';

  @override
  String get colorPaletteStyleDialogTitle => '调色板样式';

  @override
  String get colorPaletteSystem => '跟随系统（默认）';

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
  String get colorSource => '颜色来源';

  @override
  String get colorSourceDialogTitle => '颜色来源';

  @override
  String get colorSourceSystem => '系统颜色';

  @override
  String get colorSourceAlbumArt => '封面取色';

  @override
  String get themeIntensity => '主题强度';

  @override
  String get themeIntensityDialogTitle => '主题强度';

  @override
  String get themeIntensityStandard => '标准';

  @override
  String get themeIntensityMedium => '中等';

  @override
  String get themeIntensityVivid => '鲜艳';

  @override
  String get amoledTheme => 'AMOLED 纯黑';

  @override
  String get amoledThemeSupporting => '深色模式下使用纯黑背景与容器';

  @override
  String get coverShape => '封面形状';

  @override
  String get searchCoverShape => '搜索封面形状';

  @override
  String get searchCoverShapeSupporting => '搜索结果歌曲封面使用的 M3E 形状';

  @override
  String get coverShapeSupporting => '选择播放页封面的形状';

  @override
  String get coverShapeDialogTitle => '封面形状';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsGroupInterface => '用户界面';

  @override
  String get settingsGroupPlayerContent => '播放器与内容';

  @override
  String get settingsGroupPersonalization => '个性化';

  @override
  String get settingsGroupPlayback => '播放';

  @override
  String get settingsGroupDataAccounts => '数据与账号';

  @override
  String get settingsGroupSystemAbout => '系统与关于';

  @override
  String get settingsGroupSystem => '系统';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsAppearanceSupporting => '主题、语言与封面外观';

  @override
  String get settingsPlaybackAudio => '播放与音效';

  @override
  String get settingsPlaybackAudioSupporting => '均衡器与淡入淡出';

  @override
  String get settingsContent => '音乐库与歌词';

  @override
  String get settingsContentSupporting => '本地曲库、歌词与列表和搜索偏好';

  @override
  String get settingsSourcesAccounts => '音源与账号';

  @override
  String get settingsSourcesAccountsSupporting => '切换音源、登录账号与管理服务';

  @override
  String get settingsStorage => '存储与缓存';

  @override
  String get cacheCurrent => '当前缓存';

  @override
  String get cacheLocalLabel => '本地缓存';

  @override
  String get cacheSubsonicLabel => 'Subsonic 缓存';

  @override
  String get cacheLxLabel => 'LX 缓存';

  @override
  String get cacheUnlimited => '不限制';

  @override
  String get cacheClean => '清理缓存';

  @override
  String get cacheRescan => '重新扫描';

  @override
  String cacheClearFailed(String error) {
    return '清理失败：$error';
  }

  @override
  String get cacheManagement => '缓存管理';

  @override
  String get cacheOverview => '缓存概览';

  @override
  String get cacheUsed => '已使用';

  @override
  String get cacheTotal => '共';

  @override
  String get cacheFreeSpace => '释放空间';

  @override
  String get cacheTotalSize => '总缓存大小';

  @override
  String get cacheLyrics => '歌词缓存';

  @override
  String get cacheCovers => '封面缓存';

  @override
  String get cacheOther => '其他缓存';

  @override
  String get clearAllCaches => '清除所有缓存';

  @override
  String get cacheLocal => '本地';

  @override
  String get cacheSubsonic => 'Subsonic';

  @override
  String get cacheLx => '洛雪';

  @override
  String get cacheOnline => '在线接口缓存';

  @override
  String cacheOnlineLimit(int mb) {
    return '每个音源上限 ${mb}MB';
  }

  @override
  String cacheOnlineFiles(int count) {
    return '$count 个缓存文件';
  }

  @override
  String get clearOnlineCache => '清除在线缓存';

  @override
  String get cacheNetease => '网易云';

  @override
  String get cacheLimit => '缓存上限';

  @override
  String get clearGroupCache => '清除该组缓存';

  @override
  String get cacheCleared => '缓存已清除';

  @override
  String get cacheScanFailed => '读取缓存信息失败';

  @override
  String get settingsStorageSupporting => '缓存管理';

  @override
  String get settingsAbout => '关于';

  @override
  String get settingsAboutSupporting => '当前版本';

  @override
  String get searchLyrics => '搜索歌词';

  @override
  String get lyricsSearchTitleLabel => '歌名';

  @override
  String get lyricsSearchArtistLabel => '艺术家';

  @override
  String get lyricsSearchCancel => '取消';

  @override
  String get lyricsSearchConfirm => '确定';

  @override
  String get lyricsSearchNoResults => '没有找到歌词';

  @override
  String get lyricsSearchFailed => '搜索歌词失败';

  @override
  String get lyricsSearchShowMore => '查看更多';

  @override
  String get lyricsSearchCollapse => '收起';

  @override
  String get lyricsHasTranslation => '有翻译';

  @override
  String get lyricsSyncWord => '逐字';

  @override
  String get lyricsSyncLine => '逐行';

  @override
  String get lyricsSyncStatic => '静态';

  @override
  String get shufflePlaying => '随机播放中';

  @override
  String get equalizer => '均衡器';

  @override
  String get equalizerEnabled => '启用均衡器';

  @override
  String get equalizerSupporting => '调整 10 段频段增益，左右滑动查看更多';

  @override
  String get equalizerReset => '重置均衡器';

  @override
  String get equalizerPresets => '均衡器预设';

  @override
  String get equalizerPresetFlat => '平直';

  @override
  String get equalizerPresetBassBoost => '低音增强';

  @override
  String get equalizerPresetVocal => '人声';

  @override
  String get equalizerPresetTrebleBoost => '高音增强';

  @override
  String get mseb => 'MSEB';

  @override
  String get msebEnabled => '启用 MSEB';

  @override
  String get msebSupporting => 'MageSound 8-Ball 风格的参数音色调音';

  @override
  String get msebExclusiveHint => 'MSEB 与十段均衡器互斥，开启一个会关闭另一个';

  @override
  String get msebReset => '重置 MSEB';

  @override
  String get msebPresets => 'MSEB 预设';

  @override
  String get msebPresetFlat => '平直';

  @override
  String get msebPresetVocal => '人声';

  @override
  String get msebPresetWarm => '温暖';

  @override
  String get msebPresetBright => '清亮';

  @override
  String get msebBandTemperature => '整体冷暖';

  @override
  String get msebBandBassExtension => '低频延伸';

  @override
  String get msebBandBassTexture => '低频质感';

  @override
  String get msebBandNoteThickness => '音符厚度';

  @override
  String get msebBandVocals => '人声';

  @override
  String get msebBandFemaleOvertones => '女声泛音';

  @override
  String get msebBandSibilanceLf => '低频齿音';

  @override
  String get msebBandSibilanceHf => '高频齿音';

  @override
  String get msebBandImpulseResponse => '瞬态响应';

  @override
  String get msebBandAir => '空气感';

  @override
  String get loudnessNormalization => '响度均衡';

  @override
  String get loudnessMode => '响度模式';

  @override
  String get loudnessSupporting => 'ReplayGain 使用文件标签；动态响度均衡适用于无标签和在线音频';

  @override
  String get loudnessModeOff => '关闭';

  @override
  String get loudnessModeTrack => '按曲目';

  @override
  String get loudnessModeAlbum => '按专辑';

  @override
  String get loudnessModeDynamic => '动态响度';

  @override
  String get loudnessPreamp => '预增益';

  @override
  String get loudnessFallback => '无标签回退增益';

  @override
  String get loudnessTarget => '目标响度';

  @override
  String get bassEnhancement => '低音增强';

  @override
  String get bassEnhancementEnabled => '启用低音增强';

  @override
  String get bassEnhancementSupporting => '通过虚拟低音增强低频下潜感';

  @override
  String get bassEnhancementIntensity => '低音强度';

  @override
  String get dynamicsControl => '动态与失真控制';

  @override
  String get compressor => '压缩器';

  @override
  String get compressorSupporting => '压缩动态范围，让小音量细节更清晰';

  @override
  String get compressorThreshold => '阈值';

  @override
  String get compressorRatio => '压缩比';

  @override
  String get limiter => '限幅器';

  @override
  String get limiterSupporting => '防止输出削波和失真';

  @override
  String get limiterCeiling => '输出上限';

  @override
  String get spatialAudio => '声场效果';

  @override
  String get spatialExclusiveHint => '立体声扩展、空间氛围与环绕声互斥，开启一个会关闭另外两个';

  @override
  String get stereoWiden => '立体声扩展';

  @override
  String get stereoWidenSupporting => '增强左右声道差异，扩展立体声宽度';

  @override
  String get stereoWidenIntensity => '扩展强度';

  @override
  String get spatialAmbience => '空间氛围增强';

  @override
  String get spatialAmbienceSupporting => '通过早期反射和延迟增加轻微的房间空间感';

  @override
  String get spatialAmbienceIntensity => '氛围强度';

  @override
  String get surroundSound => '环绕声';

  @override
  String get surroundSupporting => '将立体声音频上混为 5.1 环绕声';

  @override
  String get surroundIntensity => '环绕强度';

  @override
  String get audioProcessing => '音频处理';

  @override
  String get audioOutput => '音频输出';

  @override
  String get audioOutputSystemDefault => '使用系统默认输出设备';

  @override
  String get fadeInOut => '淡入淡出';

  @override
  String get fadeInOutSupporting => '曲目结束前渐出，新曲起播时渐入';

  @override
  String get fadeInOutToggleSupporting => '切歌和暂停时平滑调整音量';

  @override
  String get fadeIn => '淡入';

  @override
  String get fadeOut => '淡出';

  @override
  String get gaplessPlayback => '无缝播放';

  @override
  String get gaplessPlaybackSupporting => '相邻曲目无缝衔接，并提前解析、预加载下一首';

  @override
  String get lyricsGroup => '歌词';

  @override
  String get lyricsSource => '歌词来源';

  @override
  String get lyricsSourceSupporting => '选择要启用的歌词来源';

  @override
  String get lyricsSourceTags => '歌词标签';

  @override
  String get lyricsSourceTagsIncludingServer => '歌词标签（包括服务器默认返回）';

  @override
  String get lyricsSourceLrclib => 'LRCLIB';

  @override
  String get lyricsSourceLiriqo => 'LiriQo';

  @override
  String get closeLyricsPriority => '关闭歌词来源优先级';

  @override
  String get lyricsPriorityHint => '长按并拖动调整顺序';

  @override
  String get lyricsReorderHandle => '拖动调整歌词来源优先级';

  @override
  String get lyricsPriority => '歌词来源优先级';

  @override
  String get lyricsPrioritySupporting => '按照偏好重新排序歌词源优先级';

  @override
  String get lyricsDisplayMode => '歌词显示方式';

  @override
  String get lyricsDisplayOriginalOnly => '仅原词';

  @override
  String get lyricsDisplayTranslationOnly => '仅翻译';

  @override
  String get lyricsDisplayOriginalTranslation => '原词 + 翻译';

  @override
  String get lyricsDisplayOriginalRomanization => '原词 + 罗马音';

  @override
  String get lyricsDisplayTranslationRomanization => '翻译 + 罗马音';

  @override
  String get syncScanGroup => '同步与扫描';

  @override
  String get chooseLocalLibrary => '选择本地媒体库';

  @override
  String get chooseLocalLibrarySupporting => '选择您的音乐文件夹所在的目录';

  @override
  String get chooseLibrary => '选择媒体库';

  @override
  String get syncDatabase => '同步数据库';

  @override
  String get downloadDirectory => '下载目录';

  @override
  String get downloadDirectorySupporting => '选择下载歌曲保存的目录';

  @override
  String get downloadDirectoryNotSelected => '未选择';

  @override
  String get downloadDirectoryOutsideLibrary => '该目录不在当前音乐库中';

  @override
  String get musicSourcesTitle => '音乐源配置';

  @override
  String get openSubsonicDescription =>
      '连接到您的支持opensubsonic协议的服务器，例如navidrome。';

  @override
  String get notAvailable => '暂未提供';

  @override
  String get sourceJellyfin => 'Jellyfin';

  @override
  String get sourceEmbyMusic => 'Emby音乐';

  @override
  String get sourceLxMusic => '洛雪音源';

  @override
  String get lxSourcesTitle => '洛雪音源';

  @override
  String get lxSourcesSupporting => '导入、启用和排序自定义 LX 音源';

  @override
  String get lxSourcesWarning => '音源脚本由你自行导入，应用不内置也不自动获取第三方音源。';

  @override
  String get lxImportSource => '导入音源';

  @override
  String get lxImportLocalFile => '从本地文件导入';

  @override
  String get lxImportFromUrl => '从在线地址导入';

  @override
  String get lxImportUrlTitle => '从在线地址导入';

  @override
  String get lxImportUrlLabel => '音源脚本 URL';

  @override
  String get lxImportUrlHint => 'https://example.com/source.js';

  @override
  String get lxSourceEmpty => '还没有导入音源';

  @override
  String get lxSourceEmptyHint => '点击右上角导入一个 .js 音源脚本';

  @override
  String get lxSourceImportSuccess => '音源已导入';

  @override
  String get lxSourceImportFailed => '导入音源失败';

  @override
  String get lxSourceRetry => '重试';

  @override
  String get lxSourceLoadFailed => '读取音源失败';

  @override
  String get lxSourceUninitialized => '未初始化';

  @override
  String get lxSourceInitializing => '初始化中';

  @override
  String get lxSourceReady => '可用';

  @override
  String get lxSourceFailed => '初始化失败';

  @override
  String get lxSourcePriority => '优先级';

  @override
  String get lxSourceDelete => '删除';

  @override
  String get lxSourceDeleteTitle => '删除音源？';

  @override
  String get lxSourceDeleteBody => '将移除脚本和配置，无法撤销。';

  @override
  String get lxSourceDeleteConfirm => '删除';

  @override
  String get lxSourceCancel => '取消';

  @override
  String get lxSourceNoCapabilities => '未声明能力';

  @override
  String get lxSourceEnabled => '已启用';

  @override
  String get lxSourceActive => '当前音源';

  @override
  String get searchSourceLocal => '本地音乐';

  @override
  String get searchBack => '返回';

  @override
  String get searchFilter => '筛选来源';

  @override
  String get searchFilterAll => '全部来源';

  @override
  String get searchFilterSubsonic => 'Subsonic';

  @override
  String get searchFilterLx => '洛雪音源';

  @override
  String get playbackFailed => '播放失败';

  @override
  String get searchLxCurrentSource => '当前音源';

  @override
  String get searchLxFilter => '筛选';

  @override
  String get playbackRetry => '重试';

  @override
  String get lxSourceSetActive => '设为当前音源';

  @override
  String get lxSourceClearActive => '取消当前音源';

  @override
  String get lxSourceDisabled => '已禁用';

  @override
  String get lxSourceRaisePriority => '提高优先级';

  @override
  String get lxSourceLowerPriority => '降低优先级';

  @override
  String get lxSearchTitle => '洛雪平台搜索';

  @override
  String get lxSearchEnableHint => '先启用一个洛雪音源后即可搜索';

  @override
  String get lxSearchNoResults => '没有找到歌曲';

  @override
  String get lxSearchSourceRequired => '播放前需先导入并启用支持该平台的洛雪音源';

  @override
  String get lxSourcePreparing => '正在准备洛雪音源，首次使用可能需要十几秒…';

  @override
  String get lxPlaylistSearchUnsupported => '该平台暂不支持歌单搜索，可切换到其他平台';

  @override
  String get lxPlatformNoSource => '未启用音源';

  @override
  String get lxSearchLoadMore => '加载更多';

  @override
  String get lxSearchLoadingMore => '加载中…';

  @override
  String get lxSearchFailed => '洛雪平台搜索失败';

  @override
  String get lxPlatformKw => '酷我';

  @override
  String get lxPlatformKg => '酷狗';

  @override
  String get lxPlatformTx => 'QQ音乐';

  @override
  String get lxPlatformWy => '网易云';

  @override
  String get lxPlatformMg => '咪咕';

  @override
  String get statisticsTitle => '统计';

  @override
  String get lxDefaultQuality => '默认音质';

  @override
  String get lxQuality128 => '标准 128k';

  @override
  String get lxQuality320 => '高品质 320k';

  @override
  String get lxQualityFlac => '无损 FLAC';

  @override
  String get lxQualityFlac24Bit => 'Hi-Res FLAC 24bit';

  @override
  String get commonBack => '返回';

  @override
  String get previousTrack => '上一曲';

  @override
  String get pause => '暂停';

  @override
  String get play => '播放';

  @override
  String get nextTrack => '下一曲';

  @override
  String get musicLibraryEmpty => '音乐库为空';

  @override
  String get goToSettingsScan => '前往设置选择音乐文件夹，开始扫描';

  @override
  String get nothingPlaying => '未在播放';

  @override
  String get chooseSongToPlay => '从音乐库选择一首歌曲开始播放';

  @override
  String get nowPlaying => '正在播放';

  @override
  String get fullScreen => '全屏';

  @override
  String get exitFullScreen => '退出全屏';

  @override
  String get lyrics => '歌词';

  @override
  String get shufflePlayback => '随机播放';

  @override
  String get repeatPlayback => '重复';

  @override
  String get addToPlaylist => '添加到歌单';

  @override
  String get queueButton => '队列';

  @override
  String get more => '更多';

  @override
  String get queueTitle => '播放队列';

  @override
  String queueCount(int count) {
    return '$count 首';
  }

  @override
  String get closeQueue => '关闭队列';

  @override
  String get queueEmpty => '队列为空';

  @override
  String get queueEmptySubtitle => '从音乐库选择歌曲开始播放';

  @override
  String get addToQueue => '添加到播放队列';

  @override
  String get hideLyrics => '收起歌词';

  @override
  String get showLyrics => '查看歌词';

  @override
  String get randomPlay => '随机播放';

  @override
  String get sortLabel => '排序';

  @override
  String get currentSource => '当前音源：';

  @override
  String get notConfigured => '未配置';

  @override
  String get exitSelection => '退出选择';

  @override
  String get playNow => '立即播放';

  @override
  String get playNext => '下一首播放';

  @override
  String get addToFavorites => '添加到喜欢';

  @override
  String get sortBy => '排序方式';

  @override
  String get closeSort => '关闭排序方式';

  @override
  String get noSongs => '暂无歌曲';

  @override
  String get configureSubsonicFirst => '请先配置 Subsonic 音源';

  @override
  String get loadRemoteSongsFailed => '读取远端歌曲失败';

  @override
  String get noRemoteSongsScan => '还没有远端歌曲，请先在内容设置中扫描';

  @override
  String get sourceUnavailable => '该音源暂未提供';

  @override
  String get noPlaylists => '还没有歌单';

  @override
  String get loadPlaylistsFailed => '读取歌单失败';

  @override
  String get noArtists => '还没有艺术家';

  @override
  String get loadArtistsFailed => '读取艺术家失败';

  @override
  String get noAlbums => '还没有专辑';

  @override
  String get loadAlbumsFailed => '读取专辑失败';

  @override
  String get switchToList => '切换为列表布局';

  @override
  String get switchToGrid => '切换为宫格布局';

  @override
  String get like => '喜欢';

  @override
  String releaseDate(String year) {
    return '发行日期: $year';
  }

  @override
  String get unknown => '未知';

  @override
  String albumSummary(String count, String duration) {
    return '$count首歌曲，$duration';
  }

  @override
  String get loadTracksFailed => '读取歌曲失败';

  @override
  String get noTracks => '暂无歌曲';

  @override
  String discNumber(int number) {
    return '碟片 $number';
  }

  @override
  String get durationUnknown => '时长未知';

  @override
  String totalAlbums(String count) {
    return '共 $count 张专辑';
  }

  @override
  String get topSongs => '热门歌曲';

  @override
  String get shufflePlay => '随机播放';

  @override
  String get publicData => '公开数据';

  @override
  String get noArtistBio => '暂无歌手详情';

  @override
  String get artistAlbums => '歌手专辑';

  @override
  String get artistDetails => '艺人详情';

  @override
  String get removeFromFavorites => '取消喜欢';

  @override
  String get favoriteUpdateFailed => '更新收藏状态失败';

  @override
  String get yearUnknown => '年份未知';

  @override
  String approxMinutes(int minutes) {
    return '大约 $minutes 分钟';
  }

  @override
  String get lessThanMinute => '不到 1 分钟';

  @override
  String get serverUrlRequired => '请输入服务器 URL';

  @override
  String get serverUrlInvalid => '请输入有效的服务器 URL';

  @override
  String get portInvalid => '请输入有效的端口号';

  @override
  String get usernameRequired => '请输入用户名';

  @override
  String get passwordRequired => '请输入密码';

  @override
  String get connectionSuccess => '连接成功：';

  @override
  String get syncFetchingArtists => '正在获取艺术家…';

  @override
  String syncAlbumsProgress(int count) {
    return '已获取 $count 张专辑';
  }

  @override
  String get syncFetchingAlbums => '正在获取专辑…';

  @override
  String syncTracksProgress(int completed, int total) {
    return '正在获取曲目 $completed/$total';
  }

  @override
  String syncTracksCount(int count) {
    return '正在获取曲目 $count 首';
  }

  @override
  String get syncScanning => '正在扫描…';

  @override
  String syncFailed(String error) {
    return '扫描失败：$error';
  }

  @override
  String get syncRetry => '请稍后重试';

  @override
  String syncComplete(int count) {
    return '扫描完成，共 $count 首歌曲';
  }

  @override
  String get serverUrlLabel => '服务器 URL';

  @override
  String get serverUrlSupporting => '配置URL';

  @override
  String get portLabel => '端口';

  @override
  String get portSupporting => '端口号';

  @override
  String get usernameLabel => '用户名';

  @override
  String get passwordLabel => '密码';

  @override
  String get showPassword => '显示密码';

  @override
  String get hidePassword => '隐藏密码';

  @override
  String get testingButton => '测试中…';

  @override
  String get testButton => '测试';

  @override
  String get scanningButton => '扫描中…';

  @override
  String get scanButton => '扫描';

  @override
  String get scanningSemantics => '正在扫描';

  @override
  String get lyricsNotPlayingTitle => '未在播放';

  @override
  String get lyricsNotPlayingSubtitle => '从音乐库选择一首歌曲后查看歌词';

  @override
  String get lyricsLoading => '歌词加载中';

  @override
  String get lyricsLoadFailed => '歌词加载失败';

  @override
  String get lyricsEmptyTitle => '暂无歌词';

  @override
  String get lyricsEmptySubtitle => '当前曲目没有可显示的歌词';

  @override
  String get notificationChannelName => '播放';

  @override
  String get notificationChannelDescription => 'Laetibeat 播放控制';

  @override
  String get searchSource => '搜索源';

  @override
  String get searchSourceSubsonic => 'Subsonic';

  @override
  String get searchPrompt => '搜索歌曲、艺术家和专辑';

  @override
  String get searchNoResults => '未找到相关内容';

  @override
  String get searchNoPlaylistResults => '没有找到歌单';

  @override
  String get searchNoAlbumResults => '没有找到专辑';

  @override
  String get searchNoArtistResults => '没有找到艺人';

  @override
  String get searchConfigureSubsonic => '请先配置 Subsonic 音源';

  @override
  String get searchLocalLoading => '本地音乐库加载中…';

  @override
  String get searchRemoteLoading => '正在搜索…';

  @override
  String get searchFailed => '搜索失败';

  @override
  String get homeGreetingMorning => '早上好';

  @override
  String get homeGreetingAfternoon => '下午好';

  @override
  String get homeGreetingEvening => '晚上好';

  @override
  String get shuffleRecommendations => '随机播放推荐';

  @override
  String get refreshRecommendations => '换一批推荐';

  @override
  String get recommendedQueueSource => '今天为你推荐';

  @override
  String get homeRecommendationSubtitle => '今天为你推荐的曲目是';

  @override
  String get homeGreetingQuestion => '今天想听点什么？';

  @override
  String homeGreetingWithName(String greeting, String name) {
    return '$greeting，$name';
  }

  @override
  String get searchRecentTitle => '最近搜索';

  @override
  String get searchRecentEmpty => '暂无最近搜索';

  @override
  String get searchRecentClear => '清除';

  @override
  String get searchRemoteNotSynced => '远端音乐尚未同步';
}
