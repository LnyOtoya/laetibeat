# Laetibeat 前端结构说明

> 最后更新：2026-12-18
> 分支：`refactor/pages-features-layout`（页面/业务分层与 Spotify 桌面端重构）
> 完整变更记录：`docs/refactor-pages-features-layout-changes.md`

本文档说明 `laetibeat_flutter/lib/` 当前目录结构、共享层边界、桌面/移动端入口以及新增代码的放置位置。

## 1. 启动链路

```text
lib/main.dart
  └─ bootstrap()
       ├─ 初始化 RustLib / SQLite / SharedPreferences / 播放快照 / 窗口与音频服务
       ├─ 注入平台服务 Provider（playbackBackend、windowService 等）
       ├─ 构建 ProviderContainer
       └─ runApp(ProviderScope(child: LaetibeatApp()))
            └─ lib/app/app.dart
                 ├─ 按 appSkinProvider 选择皮肤（默认 Expressive）
                 └─ AppSkin.buildRoot(context, ref)
                      ├─ ExpressiveSkin
                      └─ SpotifySkin
```

- 皮肤选择持久化键：`ui.skin`（`lib/app/skin/app_skin.dart` / `app_skin_provider.dart` / `app_skin_registry.dart`）。
- 未知皮肤名回退到 `AppSkinId.expressive`。
- `lib/app/app_mode.dart` 管理音源模式（`local` / `subsonic` / `qq` / `netease`，默认 `local`）。
- 窗口断点唯一来源：`lib/app/app_size.dart`。

## 2. 皮肤与页面目录

### 2.1 皮肤

```text
lib/skins/
  expressive/
    expressive_skin.dart
    design/
      components/   # Expressive 通用组件
      theme/        # AppTheme / theme factory / 动态取色
      tokens/       # 颜色/间距/形状/字体/动效等 token
  spotify/
    spotify_skin.dart
    design/
      tokens/spotify_tokens.dart
      theme/spotify_theme.dart
```

- 皮肤负责自己的 `MaterialApp` 根、主题与导航外观。
- Expressive 默认用于移动端；Spotify 用于桌面端。
- Spotify 移动端目前为占位页（`lib/pages/spotify/mobile/spotify_mobile_app.dart`）。
- Spotify 桌面端统一进入 `MockSpotifyShell`，设置中的“Mock 预览”开关只切换数据源（真实 Provider / Mock 假数据）。

### 2.2 页面

```text
lib/pages/
  expressive/
    desktop/
      desktop_app.dart
      shell/
      home/
      library/
      online/
      search/
      player/
      settings/
      layout/
    mobile/
      mobile_app.dart
      mobile_navigation.dart
      home/
      library/
      search/
      player/
      settings/
      stats/
      widgets/
      routes.dart
  spotify/
    desktop/
      mock/
        mock_shell.dart
        mock_pages.dart
        mock_widgets.dart
        mock_data.dart
        mock_real_adapter.dart
        spotify_lyrics.dart
        spotify_about_artist.dart
        spotify_user_page.dart
      pages/
        spotify_home_view.dart
        spotify_local_home_view.dart
        spotify_subsonic_home_view.dart
        spotify_new_releases_page.dart
        spotify_search_page.dart
        spotify_collection_page.dart
        spotify_top_list_page.dart
        spotify_settings_page.dart
        spotify_login_page.dart
        spotify_fullscreen_page.dart
      shell/spotify_shell.dart      # 旧真实壳，保留但不作为入口
      widgets/
        spotify_cover.dart
        spotify_media.dart
        spotify_track_row.dart
    mobile/
      spotify_mobile_app.dart
```

- 页面不能跨皮肤互相 import（Expressive 页面不 import Spotify 页面，反之亦然）。
- 共享业务能力放在 `lib/features/**`，不写在页面目录或 `widgets/` 里。

## 3. 共享业务层 `lib/features/`

```text
features/
  home/
    recommendation_provider.dart
  library/
    cover_cache.dart
    favorites_provider.dart
    library_refresh.dart
    library_source_filter.dart
    music_library_provider.dart
    playlist_provider.dart
    remote_browser_provider.dart
    remote_sync_provider.dart
    subsonic_provider.dart
  online/
    online_provider.dart
    online_settings.dart
    online_image.dart
    lx_search_provider.dart
    lx_track.dart
  player/
    player_provider.dart
    cover_provider.dart
    cover_color.dart
    lyric_provider.dart
    playback_session_tracker.dart
    playback_stats.dart
  search/
    search_models.dart
  settings/
    persistence.dart
    mode_host.dart
    mode_runtime.dart
    equalizer_settings.dart
    mseb_settings.dart
    loudness_settings.dart
    bass_settings.dart
    spatial_settings.dart
    dynamics_settings.dart
    gapless_settings.dart
    fade_settings.dart
    display_settings.dart
    download_settings.dart
    lyrics_settings.dart
    lx_settings.dart
    song_sort_settings.dart
    song_source_settings.dart
    appearance_color_settings.dart
    cache_actions.dart
    cache_usage_service.dart
    app_info_provider.dart
    app_update_service.dart
    theme_mode.dart
    spotify_preview_settings.dart
  stats/
    local_listen_footprint_provider.dart
```

约定：

- 写操作通过暴露的服务类调用（如 `onlineActionsProvider`、`libraryFavoriteActionsProvider`），业务函数依赖 Riverpod `Ref`，不依赖 `WidgetRef`。
- 暂不引入 Repository 层；共享状态直接复用现有 Riverpod Provider。
- 页面层不再定义共享业务 Provider。

## 4. 共享基础层

```text
lib/core/
  playback/
    playback_backend.dart
    audio_effects.dart
    mpv_audio_backend.dart
    audio_focus_service.dart
    laetibeat_audio_handler.dart
    ...
  providers/
    playback_backend_provider.dart
  services/
    window_service.dart
    directory_picker.dart
    ...

lib/shared/
  layout/app_bottom_inset.dart
  feedback/...

lib/widgets/
  player/     # 播放面板核心、lyrics_view、lx_playback_ui 等
  settings/   # 跨皮肤共享设置组件与选择器
  app_update/ # 更新弹窗等 UI
  ...
```

- `MpvAudioBackend` 负责播放引擎；系统媒体会话由 `audio_service` 独占。音频效果通过 `audio_effects.dart` 中的可选能力接口接入：`AudioEffectsController`（十段均衡器）、`MsebController`（MSEB，与均衡器互斥）、`LoudnessController`（ReplayGain 按曲目/专辑 + 动态 Loudnorm）、`BassEnhancementController`（Virtualbass）、`SpatialEffectsController`（立体声扩展 / 空间氛围 / 环绕声，三者互斥）、`DynamicsController`（压缩器 + 限幅器）、`FadeEffectsController`（afade 淡入淡出，最大 5 秒）、`GaplessPlaybackController`（mpv gapless + 下一首预取）。
- 效果链统一由 `MpvAudioBackend._applyAudioEffects` 串行写入，顺序为：淡入 → 动态响度 → 均衡器/MSEB → 低音增强 → 声场效果 → 压缩器 → 限幅器 → 淡出；`PlayerNotifier` 在启动时读取并应用持久化音效设置，并监听淡入淡出变化。
- 播放容错：mpv 网络超时 15s、缓存 10min、Demuxer 64MiB / 16MiB、预读 5s、`forceSeekable`、断线重连 `reconnect_delay_max=30`；在线解析/打开/断点恢复失败指数退避重试，在线 sidecar 未就绪时等待 `ModeHostController.waitUntilReady()`，洛雪预热可重试且后备等待 60s；队列/模式变化撤销旧的 gapless 预取。
- 播放页视觉：移动端全屏播放页使用 `PlaybackCoverScope(accentCanvas: true)`；亮色背景取 HCT tone `24..76`，暗色背景取 `18..34` 且固定白色前景；黑白封面使用中性灰。`_accentCanvasScheme` 将 `surfaceContainerLow/Container/High/Highest` 重映射为 8% / 14% / 20% / 26% 前景色混合，`secondaryContainer` 18%、`primaryContainer` 22%、`tertiaryContainer` 26%；暗色 Accent Canvas 的上一曲/下一曲使用 `surfaceContainerHigh`，播放/暂停使用 `surfaceContainerHighest`，图标文字用 `onSurface`。底部传输控制区不套外层大圆角容器。
- 移动端 MiniPlayer 生命周期：播放器 route 展开期间通过 `Offstage` 保持 MiniPlayer 挂载，避免上拉拖动时 State 被卸载后手势访问失效 `context`；减少动画设置在 `didChangeDependencies` 缓存，折叠完成后正常 pop 透明 route。
- 在线/洛雪音质：`lx_track.dart` 的 `lxOnlineFallbackQualities` 将在线默认音质映射为洛雪后备阶梯（`standard/auto → 128k`，`high → 320k → 128k`，`lossless → flac → 320k → 128k`，`hires/master → flac24bit → flac → 320k → 128k`）；洛雪默认音质选项与标签支持 `128k / 320k / flac / flac24bit`。下载功能评估后暂缓，当前保留下载目录配置与占位入口。
- 平台服务统一在 `lib/app/bootstrap.dart` 注入 Provider。
- 在线图片代理配置在 `lib/features/online/online_image.dart`，封面组件通过 `onlineImageConfigProvider` 获取代理 URL 与鉴权头。
- 在线曲目平台 id 统一通过 `onlinePlatformId(track)` 提取（兼容 `sourceExtraJson` 与 `source:id` 前缀）。

## 5. Spotify 桌面端数据接入

- 桌面入口：`lib/skins/spotify/spotify_skin.dart` → `MockSpotifyShell`。
- Mock 预览开关：`spotifyMockPreviewProvider`（`spotify.desktop.mock_preview`，默认关闭 = 真实数据）。
- 真实数据适配：`mock_real_adapter.dart` 把 `UiTrack` / `UiOnlinePlaylist` / `UiOnlineAlbum` / `OnlineArtist` / home item 映射成 Mock UI 模型（`MockCollection`、`MockTrack`），保留封面、在线 id、收藏/拥有状态与简介。
- 首页：`style_list` 曲风 chips；最近播放（歌曲/歌单/专辑/艺术家聚合）、为你打造（雷达）、推荐歌单（home feed）、个性化推荐、新发行（`album_newest`）；全部新碟页支持 `album_new` 地区分页。
- 搜索：真实歌曲/歌单/艺术家/专辑搜索复用 Mock 搜索页布局。
- 左侧音乐库：固定“我喜欢的音乐”，隐藏“已下载”，默认混排歌单/艺术家/专辑；支持创建歌单、编辑详情、删除歌单、收藏/取消收藏歌单与专辑、关注/取消关注艺术家。
- 歌单/专辑/艺术家：真实曲目、封面、简介加载；歌单内搜索/排序、添加歌曲、移除歌曲；艺术家专辑列表接入真实接口。
- 播放：真实 `playerProvider` 驱动播放控制、队列、进度、随机/循环、音量、Now Playing 面板、PlayerBar、全屏页；`PlayerNotifier.addToQueue` 用于追加队列。
- 歌词：`spotify_lyrics.dart` 解析 LRC（时间、翻译、罗马音），支持高亮、自动滚动、点击 seek；独立歌词页/全屏歌词/Now Playing 歌词卡共用。
- 艺术家卡片：`spotify_about_artist.dart` 加载 `onlineArtistDetailProvider`；无 `artistId` 时按名称搜索艺术家；点击打开艺术家页。
- 用户详情：`spotify_user_page.dart` 展示当前用户头像封面、权限标签（普通用户/会员）、昵称、签名、等级/关注/粉丝/听歌数；不显示热门歌曲，改为“用户喜欢的音乐 / 创建的歌单 / 收藏的歌单 / 收藏的专辑”四个 shelf；顶部头像读取 `onlineUserProfileProvider` 头像，菜单提供“用户详情 / 设置”（Explore 入口已移除）。
- 首页与侧栏：首页数据在页面切换期间保持存活，点击顶部主页按钮刷新（清 host 缓存并 invalidate 首页相关 Provider）；左侧音乐库分页大小对齐移动端（歌单 30 / 专辑 25 / 艺术家 30），折叠态保留拖拽把手并支持拖拽展开/折叠；右侧栏支持拖拽收缩并在过阈值后隐藏。
- 全屏与歌词：全屏歌词为顶部信息与底部控制之间的独立裁剪滚动区；从歌词页进入全屏默认显示歌词；全屏封面使用模糊封面背景 + 整屏黑色 45% 透明遮罩（无渐变）。
- 设置页：真实设置（主题/音源账号/音质/模式/登录/淡入淡出/高刷新率/导入/下载入口/缓存/预览/关于）；桌面端不提供键盘快捷键功能。
- Transfer：当前为完整 Mock 流程（选择 → 进度 → 结果/未找到/待确认），尚未接真实导入后端。
- Host 接口：`laetibeat_netease_host` 新增 `style/list`、`album/newest`、`album/new`、`user/recent/artists`、`playlist/update`、`playlist/delete`，`playlist/create` 支持空歌单，曲目映射新增 `artist_id`。

## 6. 依赖规则

允许：

```text
pages      -> features / widgets / shared / core / app / src/rust / 对应皮肤 design
features   -> core / src/rust / 其它 features（必要时）
core       -> src/rust / 平台插件
skins      -> pages（对应皮肤）/ features / app / design
```

禁止：

```text
features   -> pages
core       -> pages
widgets    -> pages（除纯展示类型外）
expressive pages -> spotify pages / skins/spotify
spotify pages    -> expressive pages / skins/expressive
页面直接创建具体平台服务（应通过 Provider/Service 接口）
```

## 7. 测试与验证

```text
test/spotify_mock_stability_test.dart      # Mock 预览壳稳定性
test/spotify_shell_stability_test.dart     # 统一壳/真实数据/歌词解析
test/desktop_shell_layout_test.dart        # Expressive 桌面壳布局
test/desktop_settings_compact_test.dart    # 桌面设置紧凑布局
test/settings_shared_components_test.dart  # 共享设置组件
test/settings_shared_pickers_test.dart     # 共享设置选择器
...
```

验证命令：

```bash
export PATH="/home/otoya/Development/flutter/bin:$PATH"
flutter analyze --no-fatal-infos
flutter test test/spotify_mock_stability_test.dart test/spotify_shell_stability_test.dart
cd laetibeat_netease_host && cargo test
```

## 8. 当前已知遗留

- Spotify 桌面端 Explore 入口已移除（旧页面代码仍保留）；Mood、Browse、Downloads 仍使用 Mock 数据。
- 左侧音乐库侧栏目前只加载移动端同尺寸第一页，滚动分页加载尚未实现。
- 和弦 UI 未迁移；Transfer 仍为 Mock 流程；下载/离线下载未接入。
- 全屏封面背景当前为 `5fcee12` 模糊背景 + 整屏黑色 45% 透明遮罩（撤销 `5ca7f77` / `9ad278e` / `23cbe4e` 后重做）。
- 旧 `SpotifyShell` 与旧 Spotify 桌面页面文件保留，但不再作为皮肤入口。
- 桌面端本地/Subsonic 页面保留能力，但真实数据接入重点在网易云在线模式。
