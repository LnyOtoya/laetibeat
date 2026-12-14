# Laetibeat 前端结构说明

> 最后更新：2026-12-14
> 当前版本：`1.5.3`，`main` 分支。

本文档说明 `lib/` 的目录组成、桌面端/移动端入口、共享层边界，以及新增页面时的放置位置。

## 1. 启动链路

```text
lib/main.dart
  └─ bootstrap()
       ├─ 识别 AppFormFactor（desktop / mobile）
       ├─ 初始化 RustLib、SQLite、SharedPreferences、播放快照
       ├─ 注入平台服务 Provider
       └─ runApp(ProviderScope(child: LaetibeatApp()))
            └─ lib/app/app.dart
                 ├─ 选择主题：AppThemeFactory.dataFor(formFactor)
                 └─ 选择入口：
                      ├─ desktop -> DesktopApp
                      └─ mobile  -> MobileApp
```

关键文件：

```text
lib/main.dart
lib/app/bootstrap.dart
lib/app/app.dart
lib/app/app_form_factor.dart
lib/app/app_destination.dart
lib/app/app_size.dart
lib/app/theme/app_theme.dart
```

平台判断只允许出现在启动装配层（`app_form_factor.dart` / `bootstrap.dart`），页面和共享组件里不再直接判断 `TargetPlatform`。

## 2. 桌面端入口

```text
lib/pages/desktop/desktop_app.dart
```

`DesktopApp` 是桌面端唯一入口，采用三栏 Shell：

```text
顶部栏
├─ 左侧可折叠侧栏
├─ 中间内容区
└─ 右侧可折叠播放器 Dock
底部 MiniPlayer：仅播放器 Dock 隐藏且存在播放内容时显示
```

桌面端默认皮肤：

```text
lib/skins/spotify_desktop/
  mock/                       # 假数据完整 UI 复刻壳（当前桌面皮肤入口）
  spotify_desktop_skin.dart   # 桌面根 App，固定 Spotify 深色主题
  spotify_tokens.dart         # Spotify 桌面颜色 / 尺寸 / 圆角 token
  spotify_theme.dart          # 桌面 ThemeData
  shell/spotify_shell.dart    # TopBar + Library + 主内容 + Now Playing + PlayerBar
  pages/spotify_home_view.dart # 桌面首页真实数据（按 AppMode 分流）
  pages/spotify_local_home_view.dart # 本地模式首页
  pages/spotify_subsonic_home_view.dart # Subsonic 模式首页
  pages/spotify_search_page.dart # 桌面搜索
  pages/spotify_settings_page.dart # 桌面设置
  pages/spotify_fullscreen_page.dart # 全屏播放 / 歌词
  pages/spotify_login_page.dart # 桌面扫码登录
  pages/spotify_collection_page.dart # 歌单 / 专辑详情
  pages/spotify_top_list_page.dart   # 排行榜详情
  widgets/spotify_cover.dart  # 在线 / 本地 / Subsonic 封面
  widgets/spotify_media.dart  # shelf / card / quick pick
  widgets/spotify_track_row.dart # 歌曲行
  widgets/spotify_shortcuts_dialog.dart # 快捷键表
```

桌面端使用 Spotify 皮肤，移动端继续使用 Expressive 皮肤；皮肤按
`AppFormFactor` 在根节点选择。`docs/spotify-desktop-skin.md` 是完整规范。

以下 `lib/pages/desktop/` 结构是旧 Material 3 桌面实现，保留作历史参考，
不再是桌面默认入口：

桌面端结构：

```text
lib/pages/desktop/
  desktop_app.dart              # 桌面 Shell 入口
  desktop_navigation.dart       # 桌面目的地、侧栏分组、模式映射
  desktop_title_bar.dart        # 顶部栏与窗口控制
  shell/
    desktop_shell_controller.dart  # 显隐、宽度、目的地状态
    desktop_sidebar.dart           # 自定义分组侧栏
    desktop_resize_handle.dart     # 拖拽分隔条
    desktop_content.dart           # 内容区嵌套 Navigator 与模式路由
    desktop_playback_dock.dart     # 右侧播放器 Dock
    desktop_mini_player.dart       # 底部 MiniPlayer
    desktop_placeholder_page.dart  # 未接入内容的占位页

  online/
    desktop_netease_home_page.dart   # 网易云桌面首页
    desktop_netease_search_page.dart # 网易云桌面搜索
    desktop_netease_library_page.dart # 网易云桌面音乐库
    desktop_netease_liked_songs_page.dart # 我喜欢的音乐
    desktop_netease_recent_page.dart      # 最近播放
    desktop_netease_followed_artists_page.dart # 关注艺术家
    desktop_netease_artist_page.dart      # 艺术家详情
    desktop_online_collection_page.dart   # 歌单 / 专辑集合
    desktop_online_tracks_page.dart  # 在线歌单 / 专辑详情

  settings/
    desktop_settings_page.dart  # 设置页
    settings_content.dart       # 设置分类内容映射
    audio/desktop_audio_settings_page.dart     # 播放器与音频
    sources/desktop_source_settings_page.dart  # 音源与账号
    storage/desktop_storage_settings_page.dart # 储存

  home/
    home_content.dart           # 本地/Subsonic 首页内容

  search/
    search_view.dart            # 本地/Subsonic 搜索内容

  layout/
    two_pane_layout.dart        # 仅用于内容区内部双栏
```

桌面 Shell 的详细设计、尺寸和阶段规划见 `docs/desktop-shell.md`。

`playlist_page.dart`、`chart_page.dart`、`desktop_home_page.dart`、`desktop_library_page.dart`、`desktop_search_page.dart` 是旧 NavigationRail 布局的遗留文件，后续迁移完成后删除。

桌面端页面组合依赖的共享组件仍在：

```text
lib/widgets/library_browser.dart
lib/widgets/settings/
lib/widgets/player/playback_panel.dart
```

这些组件没有放进 `pages/desktop/`，因为它们属于可复用业务组件或播放核心，后续移动端也可能复用。

## 3. 移动端入口

```text
lib/pages/mobile/mobile_app.dart
```

`MobileApp` 是移动端唯一入口：

- `AppMode` 提供当前模式可用的一级目的地；所有模式统一为 **首页 / 搜索 / 媒体库**
- `MobileShellPage` 以 `IndexedStack` 保留三个一级页面状态；搜索是 Shell 目的地，不再 push 搜索页面
- 整个移动端只有一个 root `Navigator`；详情、设置、搜索结果和全屏播放器都进入同一个路由栈
- `MobileShell` 在 root `Navigator` 外持续管理 MiniPlayer、`M3ENavigationBar` 底部导航和页面底部 inset
- 底栏只在一级页面（Shell 根路由）显示，不随滚动隐藏；键盘打开时底栏与 MiniPlayer 一起隐藏
- MiniPlayer 当前为 80dp 播放器 shelf：点击或上拉时通过 `PlayerSurfaceController` 驱动 top-anchored 播放页上移；sheet 顶边上移、底边快速下移覆盖固定导航栏，并使用独立不透明背景；播放页与歌词页 UI 保持不变
- 播放器队列使用第三 detent：`QueuePanel` 复用现有队列样式，`M3EReorderableDismissibleList` 提供左滑移除、右滑下一首播放和长按拖动排序；删除只影响队列，不删除音乐文件
- 移动端搜索由 `AppMode` 限定数据源与可用分类；在线结果分页加载，搜索历史按模式保存
- 系统返回按统一路由栈逐层 pop；搜索页返回先收键盘，再回到上一个一级 tab；Android 预测性返回动画仍需真机验收
- AndroidManifest 已开启 `android:enableOnBackInvokedCallback="true"`

移动端目录：

```text
lib/pages/mobile/
  mobile_app.dart               # 移动端 Shell + 一级目的地状态
  mobile_navigation.dart        # root Navigator 路由与统一页面 push
  home/
  library/                      # 音乐库、详情及子页面
  search/                       # 搜索与结果页面
  settings/                     # 设置及子页面
  player/                       # 播放器及 MiniPlayer
  stats/                        # 本地统计与网易云听歌足迹
```

移动端统计：

- 本地 / Subsonic 使用 `widgets/player/playback_stats.dart` 与 `pages/mobile/stats/` 的本地统计页。
- 网易云模式的本周 / 本月由 `pages/mobile/stats/local_listen_footprint_provider.dart` 从本机 `play_events` 聚合，年度继续使用官方报告。
- 播放会话由 `playback_session_tracker.dart` 写入 `play_events`，并携带 `playback_origin` 区分网易云原生、洛雪后备和试听。

移动端新增页面时，建议继续放在 `lib/pages/mobile/` 下，例如：

```text
lib/pages/mobile/
  home/
  library/
  search/
  player/
  settings/
  widgets/
  routes.dart
```

移动端 UI 不应 import `lib/pages/desktop/`。当前两端互不引用。

## 4. 共享层

### 4.1 共享状态与业务 Provider

```text
lib/widgets/player/player_provider.dart
lib/widgets/player/cover_provider.dart
lib/widgets/player/lyric_provider.dart
lib/widgets/player/lyrics_view.dart
lib/widgets/player/playback_backend.dart
lib/widgets/player/playback_session_tracker.dart
lib/core/playback/laetibeat_audio_handler.dart

lib/widgets/settings/music_library_provider.dart
lib/widgets/settings/subsonic_provider.dart
lib/widgets/settings/remote_sync_provider.dart
lib/widgets/settings/settings_provider.dart
lib/widgets/settings/favorites_provider.dart

lib/widgets/remote_browser_provider.dart
lib/widgets/recommendation_provider.dart
lib/widgets/player/playback_stats.dart
```

收藏状态由 `favorites_provider.dart` 统一管理：本地艺人 / 专辑 / 歌单使用 `SharedPreferences` 持久化；网易云歌曲、歌单、专辑与 OpenSubsonic starred 通过 Rust API 读写；QQ 在线收藏尚未接入。

这些 Provider 是两端共用的数据与业务状态，不应复制到桌面端或移动端页面里。

### 4.2 共享展示组件

```text
lib/widgets/library_browser.dart        # 音乐库浏览 UI
lib/widgets/online_cover.dart           # 在线音源封面与图片代理
lib/widgets/settings/                   # 设置详情内容
lib/widgets/player/playback_panel.dart  # 播放面板核心
lib/widgets/player/lyrics_view.dart
lib/widgets/player/squish_button_row.dart
lib/widgets/daily_section.dart
lib/widgets/recent_section.dart
lib/widgets/welcome_section.dart
lib/widgets/history_section.dart
```

这些组件目前主要供桌面端使用，但保留在共享目录，方便移动端后续复用或提取。

歌词数据由 `lyric_provider.dart` 汇总各来源；网易云歌词包含原词、翻译和可选罗马音，LX 来源也会提供其翻译与罗马音字段。内容设置中的歌词显示模式持久化保存，可选仅原词、仅翻译、原词 + 翻译、原词 + 罗马音或翻译 + 罗马音，默认原词 + 翻译。缺少所选翻译时回退到原词；缺少副歌词时只显示主歌词。纯文本歌词也会显示选定的副歌词。

### 4.3 共享布局契约

```text
lib/shared/layout/app_bottom_inset.dart
```

提供“页面底部需要预留高度”的统一作用域。桌面端没有该作用域时返回 0；移动端如果实现浮动播放器，可以使用它。

## 5. 平台能力与服务

```text
lib/core/providers/playback_backend_provider.dart
lib/core/services/directory_picker.dart
lib/core/services/window_service.dart
lib/core/playback/mpv_audio_backend.dart
lib/core/playback/audio_focus_service.dart
lib/core/playback/laetibeat_audio_handler.dart
```

| 服务 | 桌面端实现 | 移动端现状 |
|---|---|---|
| DirectoryPicker | Rust `rfd` 目录选择 | Android 使用 SAF tree URI；其他移动平台回退 `file_picker` |
| WindowService | 自定义 Linux `laetibeat/window` MethodChannel | `NoopWindowService` |
| PlaybackBackend | `MpvAudioBackend`（`mpv_audio_kit`） | 同左，全平台统一 |
| 系统媒体会话 | `audio_service` + `audio_service_mpris`（Linux MPRIS） | Android 使用 `AudioService.init` + `LaetibeatAudioHandler` 发布通知、队列、播放状态和媒体控制 |
| 音频焦点 | `AudioFocusService`（`audio_session`） | 同左 |

服务选择统一在 `lib/app/bootstrap.dart` 完成，页面不直接创建具体平台实现。

`MpvAudioBackend` 只负责引擎，不调用 `Player.setMediaSession`；系统媒体会话由 `audio_service` 独占，Android Manifest 显式移除了 mpv 自带的 `MpvMediaSessionService`。媒体通知封面通过曲目封面 Provider 解析，并写入临时文件后发布为系统媒体项的 `artUri`；切换曲目、来源或引擎时长变化时刷新媒体项。音频焦点、打断、duck 与耳机拔出统一由 `AudioFocusService` 处理：后端通过 `UserPauseSource` 上报“用户主动暂停”，因此打断结束后只在“因打断而暂停”时自动恢复。

## 6. 主题

```text
lib/app/theme/app_theme.dart
```

- `dataFor(AppFormFactor.desktop)`：桌面端主题配置
- `dataFor(AppFormFactor.mobile)`：移动端主题配置

两端共享 seed color 和字体回退等基础 token。移动端专属视觉修改应尽量只改 mobile 分支，避免影响桌面端。

## 7. 依赖规则

允许：

```text
desktop pages  -> widgets / core / app
mobile pages   -> widgets / core / app
widgets        -> core (必要时)
app            -> pages / widgets / core
```

禁止：

```text
desktop pages  -> mobile pages
mobile pages   -> desktop pages
widgets        -> pages
core           -> pages
```

当前已检查：

- 移动端没有 import 桌面端文件；
- 桌面端没有 import 移动端文件；
- 共享 Provider 不感知 UI 形态。

## 8. 新增页面时放在哪里

### 桌面端

1. 页面放在 `lib/pages/desktop/<feature>/`；
2. 路由/导航入口加到 `lib/pages/desktop/desktop_app.dart`；
3. 如果复用了 `lib/widgets/` 里的共享组件，注意该组件同时可能被移动端使用。

### 移动端

1. 页面放在 `lib/pages/mobile/<feature>/`；
2. 在 `lib/pages/mobile/mobile_app.dart` 的 `_buildTab()` 或自己的路由中接入；
3. 需要平台能力时，通过 `lib/core/services/` 的接口访问，不要直接在页面里写平台判断。

## 9. 当前遗留项

- `lib/pages/tmp.dart.bak` 是旧备份文件，不参与编译；确认不再需要后可删除。
- 移动端 Shell、播放器、音乐库、搜索和设置页面已接入；模式页面的具体能力与待办以 `docs/mode-pages.md` 和 `TODO.md` 为准。
- Android 本地音乐目录选择已接入 SAF tree URI；扫描部分失败可能永久漏曲目，见 `TODO.md` P2-9。
- 播放层已统一为 `MpvAudioBackend` + `audio_service`：Android 通知/锁屏/后台已验证，Linux MPRIS 通过 `audio_service_mpris` 接入，桌面完整播放链路待 Spotify 桌面 UI 完成后手测。
- iOS 最低版本 15.0、macOS 12.0；iOS 已补 `UIBackgroundModes: audio`，但尚未构建与真机验证。

## 10. 验证命令

```bash
flutter analyze
flutter test
flutter build apk --debug
flutter build linux --debug
```
