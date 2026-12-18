# refactor/pages-features-layout 重构到当前变更记录

> 记录范围：从 `main`（`d7c09a6`）分出后的全部重构提交，到当前分支状态。
> 分支：`refactor/pages-features-layout`
> 当前进展：`51b0648` 已回退三次全屏封面背景尝试并删除旧文档；随后 `4234eea` 修复全屏歌词溢出/统一全屏入口，`135403f` 将全屏封面遮罩改为纯黑色 45% 透明遮罩；`cbff72f`、`28345a2`、`a910b68`、`cb2d6a4`、`b2dafad`、`75d66fc`、`4fab7e7` 继续修复列表/卡片/折叠侧栏/首页刷新/分页，并新增当前用户头像与用户详情页；最近补齐音源配置并整体移除键盘快捷键功能。

## 1. 阶段总览

| 阶段 | 提交 | 内容 |
|---|---|---|
| 结构重构 | `04c88b4` → `8446e49` | 页面/业务分层、皮肤目录统一、主题与设计 token 拆分、共享设置与 MiniPlayer、桌面窄窗口布局、相关测试 |
| Spotify Mock 桌面 UI | `4ad13d8`、`1fdefc5`、`a171304` | Mock 壳稳定性、像素审计对齐、缺失页面与交互补齐 |
| 真实数据与统一壳 | `080f58e` → `5fcee12` | 网易云 host 接口、共享 Provider、Mock UI 壳接入真实数据、音乐库/歌单/歌词/艺术家/设置/Transfer、自定义快捷键（后续已移除） |
| 已回退的尝试 | `5ca7f77`、`9ad278e`、`23cbe4e` | 全屏封面背景遮罩/模糊三次调整，已在 `51b0648` 回退到 `5fcee12` 实现 |
| 后续修复与完善 | `4234eea` → `4fab7e7` | 全屏歌词布局/遮罩、歌曲序号/卡片溢出、首页刷新、音乐库分页与折叠/拖拽、最近播放完整数据、用户头像与用户详情页、旧文档清理 |

## 2. 结构重构（`04c88b4` → `8446e49`）

### 2.1 页面目录按皮肤收敛

- 移动端 Expressive 页面从 `lib/pages/mobile/**` 迁入 `lib/pages/expressive/mobile/**`。
- 桌面端 Expressive 页面从 `lib/pages/desktop/**` 迁入 `lib/pages/expressive/desktop/**`。
- 删除旧入口 `lib/pages/desktop/desktop_app.dart`、旧桌面设置页文件，替换为 `lib/pages/expressive/desktop/desktop_app.dart` 及对应设置页。
- 删除旧移动端设置入口 `lib/pages/mobile/settings/mobile_settings_page.dart`，替换为 `lib/pages/expressive/mobile/settings/mobile_settings_page.dart`。
- 新增共享窄窗口布局文件 `lib/pages/expressive/desktop/shell/desktop_shell_layout.dart`，配合 `lib/app/app_size.dart` 统一窗口断点。
- 删除旧断点文件 `lib/design/tokens/app_breakpoints.dart`，断点唯一来源收敛到 `lib/app/app_size.dart`。

### 2.2 业务 Provider 迁出 UI 目录

原分散在 `widgets/player`、`widgets/settings`、`pages` 下的业务 Provider 迁入 `lib/features/**`：

- `lib/features/home/`：`recommendation_provider.dart`
- `lib/features/library/`：`cover_cache.dart`、`favorites_provider.dart`、`library_refresh.dart`（新增并迁移）、`library_source_filter.dart`、`music_library_provider.dart`、`playlist_provider.dart`、`remote_browser_provider.dart`、`remote_sync_provider.dart`、`subsonic_provider.dart`
- `lib/features/online/`：`lx_search_provider.dart`、`lx_track.dart`、`online_image.dart`（新增）、`online_provider.dart`、`online_settings.dart`
- `lib/features/player/`：`cover_color.dart`、`cover_provider.dart`、`lyric_provider.dart`、`playback_session_tracker.dart`、`playback_stats.dart`、`player_provider.dart`
- `lib/features/search/`：`search_models.dart`
- `lib/features/settings/`：`app_info_provider.dart`、`app_update_service.dart`（从 `widgets/app_update` 迁入）、`appearance_color_settings.dart`、`cache_actions.dart`（新增）、`cache_usage_service.dart`、`display_settings.dart`、`download_settings.dart`、`equalizer_settings.dart`、`fade_settings.dart`、`lx_settings.dart`、`lyrics_settings.dart`、`mode_host.dart`、`mode_runtime.dart`、`persistence.dart`、`song_sort_settings.dart`、`song_source_settings.dart`、`theme_mode.dart`（新增）
- `lib/features/stats/`：`local_listen_footprint_provider.dart`
- 播放后端接口从 `widgets/player/playback_backend.dart` 移到 `lib/core/playback/playback_backend.dart`；相关 Provider 为 `lib/core/providers/playback_backend_provider.dart`。
- 删除 `lib/widgets/app_update/app_update_service.dart`（已迁入 features/settings）。
- 删除 `lib/pages/mobile/library/library_refresh.dart`（已迁入 features/library）。

### 2.3 皮肤与设计资源分离

- Expressive 的设计组件/主题/token 统一收拢到 `lib/skins/expressive/design/**`：
  - 新增 `lib/skins/expressive/design/theme/color_palette_settings.dart`；
  - `design/components/**`、`design/theme/**`、`design/tokens/**` 成为 Expressive 专属。
- Spotify 专用 token/theme 收到 `lib/skins/spotify/design/`：
  - `lib/skins/spotify/design/tokens/spotify_tokens.dart`
  - `lib/skins/spotify/design/theme/spotify_theme.dart`
- 根皮肤入口：
  - `lib/skins/expressive/expressive_skin.dart`
  - `lib/skins/spotify/spotify_skin.dart`
  - `lib/app/skin/app_skin.dart` / `app_skin_provider.dart` / `app_skin_registry.dart` 管理皮肤选择与持久化（键 `ui.skin`，默认 Expressive，未知值回退 Expressive）。
- 原 `lib/skins/spotify_desktop/**` 目录整体撤销并拆分：页面/壳移至 `lib/pages/spotify/desktop/**`，token/theme 移至 `lib/skins/spotify/design/**`。
- 新增桌面 Spotify 移动端占位入口 `lib/pages/spotify/mobile/spotify_mobile_app.dart`。

### 2.4 共享组件与设置复用

新增共享设置/播放组件并供两端复用：

- `lib/widgets/settings/settings_categories.dart`
- `lib/widgets/settings/skin_settings.dart`
- `lib/widgets/settings/appearance_color_pickers.dart`
- `lib/widgets/settings/audio_settings_controls.dart`
- `lib/widgets/settings/content_settings_pickers.dart`
- `lib/widgets/settings/cover_shape_label.dart`
- `lib/widgets/player/lx_playback_ui.dart`
- Expressive 设置分类、共享选择器、音频缓存逻辑复用；MiniPlayer 共享并解耦播放面板导航。

### 2.5 重构阶段新增测试与文档

- 新增 `test/desktop_shell_layout_test.dart`、`test/desktop_settings_compact_test.dart`、`test/settings_shared_components_test.dart`、`test/settings_shared_pickers_test.dart`。
- 更新皮肤切换、桌面导航、移动端导航/壳/MiniPlayer/搜索等测试以适配目录迁移与共享组件。
- 重构期间曾新增分析文档 `docs/architecture/current_architecture_analysis.md`、`docs/architecture/business_ui_separation_review.md`（当前已删除，内容已被 `ARCHITECTURE.md` 与本记录取代）。

## 3. Spotify Mock 桌面 UI 阶段

### 3.1 稳定性与像素审计

- `4ad13d8`：修复 Mock 桌面壳窄窗口布局稳定性，补充多窗口尺寸验收测试。
- `1fdefc5`：按 `reference/ytspot/src/renderer/src/styles.css` 对齐像素细节：
  - 扩充 `SpotifyTokens` 颜色与尺寸常量；
  - 对齐顶栏、音乐库（列表/紧凑/网格/折叠）、Now Playing/队列/歌词卡/关于卡、播放器栏三栏断点、全屏页、搜索页、Browse 网格、专辑/艺术家页、设置页行距与开关；
  - 搜索页改为吸顶 chips + 最佳结果/歌曲两栏布局。
- Mock 主题设置 `materialTapTargetSize: MaterialTapTargetSize.shrinkWrap`，修复 M3 IconButton 默认 padding 导致播放器条溢出。

### 3.2 Mock 页面与交互补齐（`a171304`）

- 补齐 Explore、Mood、More/显示全部、Downloads、Transfer、独立 Lyrics 路由、搜索最近搜索/空结果态、Queue 行更多菜单、Now Playing 完整菜单、Tooltip/Toast 触发点、滚动位置恢复、历史前进后退、键盘导航与快捷键执行。
- 集合卡片右键菜单、TopResult/Collection/Artist/Downloads 的更多菜单统一走 `showMockCollectionMenu`。
- 搜索筛选按 query 保存（`MockSpotifyShell._searchFilters`），`MockSearchPage` 改为 `StatelessWidget` + 外部 filter。
- 新增 `test/spotify_mock_stability_test.dart`，覆盖 1600/1280/1100/980/860 宽度、拖拽调宽、滚动、搜索/歌词/快捷键、Transfer、设置页等稳定性。

## 4. 真实数据接入与统一桌面壳

### 4.1 Host 接口（`laetibeat_netease_host/src/main.rs`）

新增路由：

- `GET /api/v1/style/list`：调用 `style_list`，提取最外层曲风分类（返回 `{ tags: [{id,name}] }`）。
- `GET /api/v1/album/newest`：调用 `album_newest`，映射为 `UiOnlineAlbum` 列表。
- `GET /api/v1/album/new`：支持 `area`（ALL/ZH/EA/KR/JP）、`limit`、`offset`，返回 `albums + total`。
- `GET /api/v1/user/recent/artists`：基于 `record_recent_song` 的 `ar`/`artists` 聚合作者（去重、计数、封面、来源）。
- `POST /api/v1/playlist/update`：支持修改歌单名称/简介，未传字段保留原值，转义 JSON 字符串。
- `POST /api/v1/playlist/delete`：删除歌单。
- `POST /api/v1/playlist/create`：允许空 `track_ids`（无歌曲时跳过加歌步骤）。

修改：

- `map_ne_song` 增加 `artist_id` 字段（第一作者 id），供桌面端艺术家卡片与跳转使用。

### 4.2 共享 Provider 与业务动作（`lib/features/online/online_provider.dart`）

新增模型/类型：

- `OnlineStyleTag`
- `OnlineAlbumNewPage`、`OnlineAlbumNewKey`

新增 Provider：

- `onlineStyleListProvider`
- `onlineAlbumNewestProvider`
- `onlineAlbumNewProvider`
- `onlineNeteaseRecentArtistsProvider`
- `onlineHomeRecommendedPlaylistsProvider`（提取首页 `HOMEPAGE_BLOCK_PLAYLIST_RCMD` 推荐歌单块）

新增/修改动作：

- `OnlineActions.createNeteasePlaylist` 支持空 `trackIds`，直接调用 host HTTP 创建歌单，并 invalidate 创建歌单列表。
- `OnlineActions.renameNeteasePlaylist` / `updateNeteasePlaylist` / `deleteNeteasePlaylist`。
- `onlineUpdateNeteasePlaylist` 支持名称 + 简介；更新后 invalidate 创建歌单列表与 playlist meta。
- `onlineDeleteNeteasePlaylist` 后 invalidate 创建/收藏歌单与歌单曲目 Provider。
- `onlineSetNeteasePlaylistTrack` 成功后 invalidate `onlinePlaylistTracksPageProvider` 与 `onlinePlaylistMetaProvider`。
- `onlineTrackFromJson` 读取 `artist_id` 到 `artistId`。
- `onlineLikedPlaylistProvider` 等网易云收藏/最近播放 Provider 继续复用既有实现。

### 4.3 皮肤入口与 Mock 预览开关

- `lib/skins/spotify/spotify_skin.dart` 桌面端统一返回 `MockSpotifyShell`（统一使用 Mock 壳 UI）。
- 新增 `lib/features/settings/spotify_preview_settings.dart`：
  - `spotifyMockPreviewProvider`，持久化键 `spotify.desktop.mock_preview`，默认 `false`；
  - 关闭（默认）：Mock 壳内使用真实 Provider 数据；
  - 打开：Mock 壳使用 `mock_data.dart` 假数据预览。
- 设置页（真实设置页与 Mock 设置页）都提供“预览 → Mock 预览”开关。
- 旧 `SpotifyShell` 页面保留但不再作为皮肤入口。

### 4.4 Spotify 桌面 Mock 壳数据适配与页面功能

新增适配层：

- `lib/pages/spotify/desktop/mock/mock_real_adapter.dart`：将网易云歌单、专辑、艺术家、首页 home item、单曲映射为 `MockCollection`/`MockTrack`，支持真实封面、在线来源、用户拥有标记与简介。
- `MockCollection` 扩展字段：`coverUrl`、`onlineSource`、`ownedByViewer`、`description`、`withTracks`。
- `MockTrack` 扩展字段：`coverUrl`、`realTrack`。
- `MockArtwork` 支持 `coverUrl`，通过 `SpotifyCover` 显示真实封面并保留渐变图标回退。

首页（真实模式）：

- 顶部 chips：全部、为你推荐、最近播放、新发行 + `style_list` 曲风分类，点击曲风显示“曲风详情页暂未开放”。
- shelves：最近播放（歌单/专辑/艺术家/歌曲混合）、为你打造（雷达歌单）、推荐歌单、个性化推荐、新发行（`album_newest`）。
- 快捷入口来自每日推荐歌曲；底部“为你推荐”歌曲表使用每日推荐歌曲。
- 新建 `lib/pages/spotify/desktop/pages/spotify_new_releases_page.dart`：全部新碟页面，支持地区筛选与分页加载。

搜索：

- 真实模式下接入歌曲/歌单/艺术家/专辑搜索 Provider，复用 Mock 搜索页的 TopResult、分类 chips、空结果状态。
- 最近搜索仍持久化到 SharedPreferences。

左侧音乐库：

- 默认隐藏“已下载”，固定“我喜欢的音乐”首位。
- 默认混排歌单、艺术家、专辑（歌单→艺术家→专辑轮询交替，不再按类型分组）。
- 使用 `onlineLikedPlaylistProvider`、`onlineCreatedPlaylistsPageProvider`、`onlineCollectedPlaylistsPageProvider`、`onlineCollectedAlbumsPageProvider`、`onlineFollowedArtistsPageProvider`。
- 创建播放列表接入真实接口；重命名/编辑详情、删除歌单接入 host 接口，删除前确认并返回上一页。
- 歌单静音/歌单页收藏、专辑收藏接入 `onlineNeteasePlaylistFavoriteProvider` / `onlineNeteaseAlbumFavoriteProvider` 与 `LibraryFavoriteActions`。
- 艺术家关注/取消关注接入 `onlineArtistFollowInfoProvider` 与 `onlineActionsProvider.setArtistFollow`。
- 艺术家详情页专辑 shelf 接入 `onlineArtistAlbumsPageProvider`。

歌单详情页：

- 歌单内搜索（标题/艺术家/专辑）、排序（自定义顺序/标题/艺术家/专辑/时长，按歌单记忆）、空结果态。
- 编辑详情弹窗（名称 + 简介），展示简介与真实封面。
- 添加歌曲弹窗：搜索在线歌曲并逐首加入歌单；歌曲行更多菜单支持“从歌单移除”。
- 收藏/取消收藏真实化；创建者歌单隐藏收藏按钮。

播放与队列：

- 真实模式播放、暂停、上一首、下一首、进度、随机、循环、音量、静音、队列、拖拽排序、移除队列项接入真实 `playerProvider` 与播放后端。
- `PlayerNotifier.addToQueue` 新增追加队列能力。
- 右侧 Now Playing / Queue / PlayerBar / Fullscreen 使用真实 `PlayerState` 数据；无当前曲目时显示占位状态。
- Now Playing“关于艺术家”卡片新增 `spotify_about_artist.dart`，通过 `onlineArtistDetailProvider` 加载照片、名称、简介、歌曲/专辑数；无 `artistId` 时搜索艺术家；点击进入真实艺术家页。
- “添加到播放列表”弹窗（`_SaveToPlaylistDialog`）：列出创建/收藏歌单，逐首添加，支持现场新建歌单并加入当前歌曲。
- 旧 `MockCollectionPage`/`MockHomePage` 等组件支持传入真实数据，Mock 预览仍可复用原假数据。

歌词：

- 新增 `lib/pages/spotify/desktop/mock/spotify_lyrics.dart`：
  - LRC 解析（多时间标签、毫秒、翻译、罗马音）；
  - 当前行高亮、自动滚动、点击歌词 seek；
  - 独立歌词页、全屏歌词、Now Playing 歌词卡共用；
  - 真实模式使用 `onlineLyricProvider`（键使用 `onlinePlatformId(track)`），包含加载、失败重试、纯音乐/空歌词状态。
- Mock 预览保留“第 X 行歌词”占位。

设置：

- `lib/pages/spotify/desktop/pages/spotify_settings_page.dart` 扩展：
  - 主题、音源与账号、默认音质、模式切换、登录/退出、在线服务状态；
  - 播放：淡入淡出开关、淡入/淡出时长；
  - 显示：高刷新率；
  - 导入与存储：从 Spotify 导入、下载管理、清除在线缓存；
  - 预览：Mock 预览开关；
  - 关于。
- 键盘快捷键功能（`spotify_shortcuts_settings.dart`、`spotify_shortcuts_dialog.dart`、设置/头像菜单入口与壳内快捷键绑定）后续已整体移除。

Transfer：

- `MockTransferPage` 扩展为“选择 → 导入中 → 结果”流程：
  - 导入进度、当前项目、逐项状态、停止/继续/重新开始；
  - 结果统计、未找到项目区、待确认匹配区（保留/更改 Mock 交互）。

### 4.5 文档与测试（本阶段）

- 文档：本文件、`docs/spotify-desktop-skin.md`、`ARCHITECTURE.md`、`laetibeat_flutter/lib/ARCHITECTURE.md`、`CHANGELOG.md` 更新。
- 测试新增/扩展：
  - `test/spotify_mock_stability_test.dart`（Mock 预览壳稳定性）；
  - `test/spotify_shell_stability_test.dart`（真实壳/统一壳渲染、无 sidecar 降级、Provider 数据渲染进 Mock 首页、Mock 开关持久化、皮肤根切换、全屏/设置等）；
  - host 单测 `cargo test` 8 项通过；
  - `flutter analyze --no-fatal-infos` 0 error（仅遗留 4 个既有 warning：`mobile_library_page.dart` 3、`album_card.dart` 1）。

## 5. 全屏封面背景调整、回退与后续修复

### 5.1 回退记录（`51b0648`，已提交）

按要求，代码回退到 `5fcee12` 版本，撤销其后三个全屏封面背景尝试：

- 回退 `5ca7f77`「修复全屏封面页顶部缺少暗色遮罩」
- 回退 `9ad278e`「修正全屏封面背景模糊层与统一暗色遮罩」
- 回退 `23cbe4e`「修复全屏封面背景顶部漏出未遮罩亮条」

回退文件：

- `lib/pages/spotify/desktop/mock/mock_shell.dart`
- `lib/pages/spotify/desktop/widgets/spotify_cover.dart`

### 5.2 后续调整（`135403f`）

- 全屏封面背景保留 `5fcee12` 的 `SpotifyBlurredCover`（`ImageFiltered` + `Transform.scale`）。
- 暗色遮罩去掉渐变，改为整屏统一的 `Colors.black` 45% 透明遮罩，顶部与底部一致，没有透明平台。
- 此前把背景改为低分辨率封面放大的尝试（`b11469f`）也已回退。

### 5.3 后续交互修复与用户详情（`4234eea` → `4fab7e7`）

- `4234eea`：全屏歌词改为夹在顶部信息行与底部控制区之间的 `Expanded + ClipRect` 滚动区域，修复歌词滚动覆盖/超出；从内容区歌词页进入全屏（底部全屏按钮）默认显示歌词，其他页面进入全屏仍显示封面。
- `135403f`：全屏封面改用纯黑色半透明遮罩。
- `cbff72f`：
  - 歌曲列表序号列加宽到 24 并使用 `FittedBox(scaleDown)` 单行显示，修复两位及以上序号上下换行；
  - 首页卡片副标题改为单行省略号，卡片额外高度先调为 52；
  - 首页数据 Provider 在页面切换期间保持存活，返回首页不自动刷新；点击顶部主页按钮清空 host 缓存并 invalidate 首页相关 Provider，返回兜底回首页不刷新。
- `28345a2`：首页卡片 `shelfCardExtraHeight` 52 → 56，给单行副标题留字体行高安全余量，修复 1px RenderFlex 溢出。
- `a910b68`：折叠态音乐库移除 `.take(12)`，改用完整可见列表并支持上下滚动。
- `cb2d6a4`：左侧音乐库默认分页大小对齐移动端：创建/收藏歌单 30、收藏专辑 25、关注艺术家 30；保存到歌单弹窗同步为 30。
- `b2dafad`：首页“最近播放”取消每类 `.take(6)`，shelf 与“显示全部”使用完整歌曲/歌单/专辑/艺术家数据。
- `75d66fc`：
  - 左侧折叠态始终保留拖拽把手；从 72px 累计拖拽，超过阈值展开到 280–400px，向左拖过阈值折叠；
  - 右侧栏拖拽改为累计宽度，向右可收缩到 280px，继续拖过阈值隐藏右侧栏，可通过播放器栏按钮重新打开；
  - 测试更新折叠/拖拽/右侧折叠重开用例。
- `4fab7e7`：
  - 顶部右侧头像读取 `onlineUserProfileProvider` 的当前用户头像，未登录/加载失败回退人物图标；
  - 移除头像菜单“探索”项；
  - 头像菜单新增“用户详情”入口；
  - 新增 `spotify_user_page.dart`：用户封面使用头像，显示用户权限（普通用户 / 会员标签）、用户名、签名、等级/关注/粉丝/听歌数；移除热门歌曲；改为“用户喜欢的音乐 / 创建的歌单 / 收藏的歌单 / 收藏的专辑”四个 shelf；未加载 liked 歌单时点击播放会解析喜欢的歌单后播放。
- `51b0648` 之后同时删除了 6 篇过时历史文档，并清理了 `ARCHITECTURE.md`、`PLAN.md`、`README.md`、`docs/desktop-shell.md` 等文档引用；`docs/spotify-desktop-skin.md` 在 `.gitignore` 中，本地已同步但未纳入版本控制。

### 5.4 移除键盘快捷键功能（本轮）

- 删除 `lib/features/settings/spotify_shortcuts_settings.dart` 与 `lib/pages/spotify/desktop/widgets/spotify_shortcuts_dialog.dart`；
- 移除 Spotify 桌面设置页“快捷键”分组与 Mock 设置页“键盘快捷键”入口；
- 移除头像菜单“键盘快捷键”项；
- 移除 `MockSpotifyShell` 与旧 `SpotifyShell` 的 `CallbackShortcuts` 绑定、快捷键录制/持久化引用及仅用于快捷键的辅助方法；
- 更新 `test/spotify_mock_stability_test.dart`（全屏/歌词流程改用界面按钮，校验无快捷键入口）并移除 `test/spotify_shell_stability_test.dart` 的快捷键 Provider 测试；同步更新 `ARCHITECTURE.md` 与 `CHANGELOG.md`。

## 6. 当前未完成/后续项

- Explore 入口已从头像菜单移除（旧路由/`MockExplorePage` 代码仍保留）；Mood、Browse、Downloads 仍是 Mock 数据展示。
- 和弦 UI（吉他/尤克里里/钢琴和弦图、和弦栏/谱、乐器切换、悬停和弦形状、设置项）未实现。
- Transfer 的导入进度与结果目前为 Mock 流程，未接真实导入后端。
- 下载按钮/下载队列/离线下载未接入，Downloads 页仍为 Mock。
- 左侧音乐库侧栏目前只加载第一页（分页大小已对齐移动端），尚未实现滚动到底部继续加载下一页。
- 全屏封面背景当前为 `5fcee12` 模糊背景 + 整屏黑色 45% 透明遮罩（无渐变）；如后续需要更柔和遮罩可再调整。
- 旧 `SpotifyShell`、`spotify_*` 旧页面仍保留但不再作为皮肤入口，后续可清理或复用。
- 旧 Expressive 桌面壳页面已整理到 `lib/pages/expressive/desktop/`，但部分页面仍为历史实现。
