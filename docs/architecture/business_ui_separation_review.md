# Laetibeat 架构复审：在不做大重构的前提下分离业务逻辑与 UI

> 复审日期：2026-12-16  
> 代码基线：`main` @ `d7c09a6`（全平台迁移到 `mpv_audio_kit` 之后）  
> 审查对象：`laetibeat_flutter/lib` 与现有 `docs/architecture/current_architecture_analysis.md`  
> 目标：**不推倒重写、不迁移全部页面、不要求现在实现多皮肤切换，只把业务逻辑与 UI 的边界逐步理清。**  
> 本文是对上一版审查的修订：保留有效的代码事实，撤回过度的架构改造建议。

---

## 0. 一句话结论

当前项目比上一版审查描述的更接近目标：

- **大部分业务状态已经在 Riverpod Provider / Notifier 里**，UI 主要是读取状态和渲染；
- 真正需要处理的是 **“哪些逻辑不该写在页面里”** 和 **“哪些业务文件不该依赖 UI 类型”**；
- 不需要新建完整 Repository 数据层，不需要把 3 万行页面迁进 `skins/expressive`，不需要为了多 Skin 做 `AppSkin v2` / `ResolvedSkin`，也不需要先删或替换 Spotify Mock。

最小可行路线是：

1. 明确一条单向边界：**UI → 业务状态/控制器 → 平台/Rust**；
2. 先拆 4 类真正混杂的文件（页面里的持久化与流程、Provider 文件里的 UI 类型、UI 文件里的 Provider、主题层反向依赖）；
3. 其余文件按功能迭代时顺手迁移，不做全量目录搬迁。

---

## 1. 对上一版审查的修正

上一版把“未来可能需要的多 Skin 架构”当成了当前必做目标，因此把很多正常演进中的代码判成了严重问题。下面这些判断应撤回或降级：

| 上一版判断 | 复审判断 | 原因 |
|---|---|---|
| 桌面运行 Mock Spotify 是 S1 功能问题，真实实现在“死代码” | **保留现有 Mock 作为预览界面，不是架构缺陷** | Spotify 桌面尚未完成，用 Mock 提前浏览视觉是明确的产品选择。真实 `SpotifyShell` 是后续替换实现，不是需要立刻清理的死代码。 |
| `app.dart` 硬编码设备形态到皮肤，`ui.skin` 不读，是 S1 | **当前不需要皮肤切换，不必改** | 当前产品就是移动 Expressive、桌面 Spotify（预览）。`appSkinProvider` 可留作未来能力，不需要现在补 `supportedFormFactors`、`ResolvedSkin` 和设置入口。 |
| 页面没有迁入 `skins/expressive`，不是真正皮肤 | **这不是当前问题** | 页面在 `pages/mobile` 也能正常分离业务与 UI；目录搬迁只解决“目录纯度”，不解决本目标，且会产生巨大 diff。 |
| 没有数据层，只有 162 个顶层 Provider，需要大建 Repository | **不需要整体引入 Repository** | Provider / Notifier 本身就是当前项目的业务状态层，Provider 内部直接调用 Rust API 是合理的。只有“页面绕过 Provider 直接做业务”和“业务函数依赖 WidgetRef/BuildContext”需要处理。 |
| `core → widgets` 是严重反向依赖，要上提播放接口并大改播放链路 | **只需小范围调整位置/归属** | 主要是 `playback_backend.dart`、`player_provider.dart` 放在 `widgets/player` 导致的目录语义问题；不需要重写播放引擎或状态机。`mpv_audio_kit` 迁移已经完成，保持行为不动。 |
| `design → widgets` 是 S2，需要引入 `SkinThemeInput`、`SkinThemeBuilder` | **值得做，但只是一个小拆分** | `MaterialYouThemeHost` 只需要不再直接读播放器和设置 UI 文件，可以先用传参/一个主题输入 Provider 解决，不必建立完整主题契约体系。 |
| God Object / 超大文件必须先拆 | **不是前置条件** | `online_provider.dart`、`player_provider.dart`、`online_detail_pages.dart` 可以继续存在。只在提取逻辑或修 bug 时拆分，不为行数拆分。 |
| 死代码、旧桌面壳、未使用设计组件需要清理 | **可选清理，不是架构任务** | `pages/desktop` 是历史资产，Mock 是预览资产；留着不影响业务/UI 分离。 |
| `playback_panel.dart → pages/mobile` 是必须解决的问题 | **降级为以后做 UI 复用时的优化** | 这是 UI 组件依赖 UI 页面，不是业务逻辑泄漏。当前可以不动；将来要把播放面板复用到别的界面时再改成回调/导航注入。 |
| 需要建立 15+ 契约与边界测试 | **可先不加复杂测试，按文件规则推进** | 现阶段更重要是拆出第一批纯逻辑文件，边界检查可在有稳定路径后再加轻量测试。 |

> 结论：**上一版 11–20 周的迁移计划不适用于当前目标。** 当前目标不需要做多 Skin 架构，也不应该先动 Mock / 旧桌面 / 导航体系。

---

## 2. 当前代码真实现状

### 2.1 已经做对、应当保留的部分

- **业务状态主要在 Riverpod 中**：全库约 162 个顶层 Provider，`player_provider.dart` 管理播放状态，`mode_host.dart` 管理 sidecar 生命周期，`music_library_provider.dart` 管理本地库状态，`LyricsRepository` 管理歌词来源。这些本来就是业务层，不应因为文件放在 `widgets/` 就认为架构错误。
- **播放后端有抽象**：`playback_backend.dart` + `MpvAudioBackend`，页面不直接碰 mpv。
- **设置持久化有集中入口**：`sharedPreferencesProvider` 在 `persistence.dart`，大多数设置已经通过 Notifier 读写，不是散落读写。
- **模式切换有控制器**：`ModeHostController.switchTo()` 已经集中处理暂停、停 host、切模式、启动新 host；移动端页面只是调用它。
- **当前可以继续积累功能**：`flutter test` 全绿（75 通过、1 跳过），`flutter analyze` 无 error，仅有 4 个 warning 和若干 info；不需要先停下来做大重构。

### 2.2 真正影响“业务逻辑与 UI 分离”的 4 类问题

#### 类型 A：页面直接承担业务规则与持久化

典型文件：

- `pages/mobile/search/mobile_search_page.dart`
- `pages/mobile/search/mobile_search_inline_view.dart`
- `skins/spotify_desktop/pages/spotify_search_page.dart`
- `pages/desktop/online/desktop_netease_search_page.dart`
- `pages/desktop/search/search_view.dart`

这 5 个 UI 文件各自实现了搜索历史的加载、去重、上限裁剪、写入和清除，直接读写 `SharedPreferences`，键名还出现 `search.recent_queries`、`search.recent_queries.netease` 和 `searchHistoryKeyForMode()` 多种规则。搜索历史不是 UI 细节，而是可复用的业务状态；不管哪个皮肤/页面，都应调用同一个控制器。

其他同类：

- `pages/mobile/settings/online/mobile_online_login_page.dart` 与 `skins/spotify_desktop/pages/spotify_login_page.dart`：两套几乎相同的二维码登录状态机，直接调用 `rust_online.onlineQrCreate/onlineQrCheck`。
- `skins/spotify_desktop/pages/spotify_settings_page.dart`：`_switchMode`、`_logout` 直接编排模式切换/退出登录；移动端 `mobile_source_settings_page.dart` 也有一套。
- `pages/mobile/settings/sources/lx/mobile_lx_sources_page.dart`：页面直接增删改查 LX 音源（`rust_lx.importLxSource/setLxSourceEnabled/...`）。
- `pages/mobile/settings/storage/mobile_storage_settings_page.dart`：页面直接调用缓存清理 Rust API。
- `pages/mobile/home/online_daily_page.dart`：页面直接调用创建歌单 API。
- `pages/mobile/library/playlists/playlist_actions.dart`：把“选择本地/远程歌单”的 UI 流程和实际修改歌单的 Rust 调用混在一个函数里。

这些地方的共同问题是：**页面既负责展示/交互，又负责状态变更、API 调用、错误处理与持久化**。一旦另一个 UI（例如未来真正的 Spotify 桌面）要复用，只能复制逻辑。

#### 类型 B：业务文件依赖 UI 类型（`WidgetRef` / `BuildContext` / material 组件）

虽然 Provider 承担了业务状态，但不少“业务动作函数”接收 `WidgetRef`，甚至直接在业务文件里弹 Snackbar、做导航：

- `widgets/settings/online_provider.dart`
  - `onlineClearCache(WidgetRef ref)`；
  - `onlineSetArtistFollow(WidgetRef ref, ...)`、`onlineSetUserFollow`、`onlineSharePrivateResource`、`onlineSendPrivateMessage`、`onlineSetNeteasePlaylistTrack`、`onlineCreateNeteasePlaylist` 等全部接收 `WidgetRef`。
- `widgets/settings/favorites_provider.dart`
  - `setNeteaseSongFavorite(WidgetRef ref, ...)`、`toggleNeteaseSongFavorite`、`toggleSubsonicSongFavorite` 等接收 `WidgetRef`。
- `widgets/playlist_provider.dart`
  - `resolveLocalPlaylistTracks(WidgetRef ref, ...)` 是纯数据解析，却接收 `WidgetRef`。
- `pages/mobile/library/library_refresh.dart`
  - `refreshLibrarySources(WidgetRef ref)` 编排多个业务 Provider，接收 `WidgetRef`。
- `widgets/player/lx_search_provider.dart`
  - 文件同时包含 `LxRuntimeNotifier` 业务状态、`lxSearchProvider`，以及依赖 `BuildContext` / `AppLocalizations` / `M3ESnackbar` 的 `ensureLxPlayable()`、`lxPlaybackStatus()` UI 辅助函数。
- `widgets/settings/lyric*`、`cover_shape_settings.dart`、`appearance_color_settings.dart` 等设置文件中，Notifier 与 `showPicker`/`M3ESnackbar`/`AppLocalizations` 文案函数混在一起。

`WidgetRef` 是 UI 层才有的上下文句柄。业务函数接收它，意味着这段逻辑只能在 Widget 树里运行，也无法直接写单元测试或在后台服务/系统媒体控制器里复用。

#### 类型 C：Provider / 业务逻辑定义在 UI 文件里

- `widgets/settings/appearance_color_settings.dart`：`AppColorSource`、`AppColorSourceNotifier`、`appColorSourceProvider` 等主题业务定义在设置 UI 文件中。
- `widgets/settings/color_palette_settings.dart`、`cover_shape_settings.dart`、`display_settings.dart`、`download_settings.dart`、`equalizer_settings.dart`、`online_settings.dart`、`song_sort_settings.dart`、`song_source_settings.dart` 同样把 Notifier 和页面组件混在一起。
- `widgets/online_cover.dart`：既是 `OnlineCover` Widget，又定义了 `onlineCoverColorProvider` 和 `onlineImageProxyUrl()` / `onlineImageRequestHeaders()` 图片代理业务逻辑。
- `pages/mobile/home/online_home_content.dart`：在页面文件内部定义 `_seedRecommendationProvider`、`_privateFmModeSongsProvider`。
- `pages/mobile/library/library_source_filter.dart`、`pages/mobile/library/widgets/library_detail_scaffold.dart`（`detailCoverColorProvider`）、`pages/mobile/stats/local_listen_footprint_provider.dart`：Provider 在页面目录中，而非业务层。

结果不是功能出错，而是**谁想复用这些状态就必须 import 某个 UI 页面**。例如 `skins/spotify_desktop/widgets/spotify_cover.dart` 为了拿到图片代理 URL，必须 import Expressive 的 `widgets/online_cover.dart`。

#### 类型 D：底层/主题层反向依赖业务 UI 目录

- `design/theme/material_you_theme_host.dart` 直接 import：
  - `widgets/player/cover_provider.dart`（读取当前播放封面颜色）；
  - `widgets/settings/appearance_color_settings.dart`（读取主题设置枚举和 Provider）。
- `core/playback/*` 直接 import `widgets/player/player_provider.dart`、`widgets/player/playback_backend.dart`。
- `lib/app/app_mode.dart`、`app_locale.dart` 依赖 `widgets/settings/persistence.dart`（位置问题，影响较小）。

这类问题的影响被上一版夸大了：不影响当前运行，也不需要重写播放器。但它会让“主题/播放核心”无法脱离 UI 目录独立理解或测试。最小修复是移动少量接口/输入，不是重新分层整个项目。

### 2.3 量化现状（用于判断优先级）

| 项目 | 当前情况 |
|---|---|
| 非生成 Dart 文件 | 258 个 / 约 73,400 行 |
| 顶层 Provider | 162 个（主要位于 `widgets/settings` 97、`widgets/player` 24） |
| 直接 import `src/rust/api` | 83 个文件，其中 `pages/mobile` 34、`skins` 11、`pages/desktop` 10 |
| UI 页面直接读写 prefs | 6 个文件（移动搜索 2、旧桌面 3、Spotify 搜索 1） |
| 页面目录内定义 Provider | `online_home_content`、`library_source_filter`、`library_detail_scaffold`、`local_listen_footprint_provider`、`desktop_shell_controller` 等 |
| 业务函数接收 `WidgetRef` | `online_provider`、`favorites_provider`、`playlist_provider`、`library_refresh`、`lx_search_provider` 等 |

> 注意：83 个文件 import Rust API 不代表 83 个都要改。**Provider 内直接调用 Rust API 可以保留**；只要求 UI 页面不把业务规则塞进 Widget，以及业务文件不依赖 UI 类型。

---

## 3. 目标边界：只做“业务/UI 分离”，不做大架构改造

### 3.1 推荐的依赖方向

```text
UI（pages / widgets / skins / design 组件）
        │ 只能 watch/read 状态，调用控制器方法
        ▼
业务状态层（Riverpod Provider / Notifier / 纯 Dart 业务助手 / 控制器）
        │ 调用平台能力与 Rust API
        ▼
core / src/rust 生成 API
```

不要求现在建立 `data/`、`repository/`、`domain/` 等新层。现有 Provider 就是业务层；需要的是把混在 UI 里的 Provider/业务动作挪回业务层，并阻止业务层反向依赖 UI。

### 3.2 三条可执行的规则

1. **业务文件不依赖 UI**
   - 纯业务文件（Provider / Notifier / Service / Controller）不应 import `material_3_expressive`、`material_ui`、`pages/**`；
   - 不应接收 `BuildContext` / `WidgetRef`，不应弹 Snackbar / Dialog / 导航；
   - 需要错误提示时，业务层返回结果或错误状态，由 UI 决定怎么展示。

2. **UI 不直接做业务动作与持久化**
   - 页面和 Widget 不直接调用 `SharedPreferences` 做业务存储，不直接调用 Rust API 做业务变更；
   - 页面通过 Provider / Controller 读取状态和触发动作；
   - 读取型 `FutureProvider` 仍可由业务层内部调用 Rust API，**不需要为每个 API 包一层 Repository**。

3. **位置可以渐进迁移，规则先不新增违规**
   - 不要求把 162 个 Provider 一次性搬出 `widgets`；
   - 新增逻辑直接放到业务目录；被修改的旧文件如果已经混层，顺手机械拆出纯逻辑部分；
   - 目录名建议固定为 `lib/state/`（或 `lib/features/`，任选一种并保持一致），例如：
     ```text
     lib/
       pages/            # UI 页面，保留原位
       widgets/          # 可复用 UI 组件；逐渐只保留 Widget
       skins/            # 皮肤 UI，保留现状
       design/           # 设计系统 UI，保留现状
       state/            # 新增：业务状态 / Notifier / 纯业务助手
         player/
         settings/
         online/
         library/
         search/
       core/             # 平台/引擎能力
     ```
   - 移动文件时只改 import，不改行为；按域分小提交，不搞一次搬完。

---

## 4. 最小改造清单

### 4.1 第一批：直接针对当前活跃代码，低风险

按“收益 / 改动量”排序，建议每次只做一个独立小提交。

#### ① 主题设置与 `MaterialYouThemeHost` 解耦（最推荐先做）

**问题**：`design/theme/material_you_theme_host.dart` 直接读播放器的封面颜色和设置 UI 文件里的 Provider/枚举。

**最小做法**：

- 把 `AppColorSource`、`AppThemeIntensity`、`AppColorSourceNotifier`、`AppThemeIntensityNotifier`、`appColorSourceProvider`、`appThemeIntensityProvider`、`amoledThemeProvider` 等纯状态从 `appearance_color_settings.dart` 抽到业务文件（例如 `state/settings/appearance.dart`）；原设置 UI 文件只保留展示与选择器。
- 让 `MaterialYouThemeHost` 通过构造参数接收 `colorSource`、`intensity`、`artworkColor` 等输入；由 `ExpressiveSkin.buildRoot`（组合层）读取 `playbackCoverProvider` 和主题 Provider 后传入。
- `color_palette_settings.dart`、`cover_shape_settings.dart` 可以按同样方式处理，但先做主题链路即可。

**收益**：去掉 `design → widgets` 反向依赖，不需要建立完整 `SkinThemeInput` / `SkinThemeBuilder` 契约。

#### ② 搜索历史抽成一个业务控制器

**问题**：移动搜索页、内联搜索视图、Spotify 搜索页、旧桌面搜索页各自读写 prefs，键规则和上限不一致。

**最小做法**：

- 新建一个纯业务文件（例如 `state/search/search_history.dart`），提供一个按 `AppMode` 读取的 Notifier / Controller，负责：
  - 键名规则（保留现有键与旧键兼容）；
  - 添加、去重、限制数量、清空；
  - 只暴露 `List<String>` 状态与 `remember/clear` 方法。
- 移动端 `mobile_search_page.dart`、`mobile_search_inline_view.dart` 改为读取该 Provider；Spotify 真正页面以后接上时复用同一个控制器。
- 旧 `pages/desktop` 如果不再维护，**不必为了统一专门去改它**，避免把精力花在历史页面上。

**收益**：直接消灭 UI 里的 prefs 读写和重复业务规则；后面 Android/iOS 搜索历史行为不会漂移。

#### ③ 把 Provider 里的 UI 辅助函数移出去

**问题**：`lx_search_provider.dart` 等业务文件依赖 `BuildContext`、`WidgetRef`、M3E Snackbar。

**最小做法**：

- 将 `lxPlaybackStatus`、`ensureLxPlayable`、`lxPlatformLabel` 等依赖 UI/本地化的函数移到 UI 侧 helper 文件（如 `widgets/player/lx_playback_ui.dart`），`lx_search_provider.dart` 只保留 `LxRuntimeNotifier`、`lxSearchProvider` 和纯 Dart 逻辑。
- 将业务动作函数中的 `WidgetRef` 参数去掉：
  - 优先改成 Notifier 方法（`ref` 由 Notifier 自己持有）；
  - 或至少接收 `Ref` 而非 `WidgetRef`；
  - `onlineClearCache`、`onlineSetArtistFollow` 等在线动作放进 `OnlineActions` / Notifier，UI 只调用方法并处理自己的 Snackbar。
  - `favorites_provider.dart`、`playlist_provider.dart` 的 `resolveLocalPlaylistTracks`、`library_refresh.dart` 同步处理。

**收益**：业务动作不再绑定 Widget 树，能独立测试，也能被系统媒体服务/后台任务复用。此项按文件逐个改，不需要一次性全部完成。

#### ④ 把图片代理业务从 `online_cover.dart` 抽出来

**问题**：`widgets/online_cover.dart` 同时是封面 Widget 和 `onlineCoverColorProvider` / `onlineImageProxyUrl` / `onlineImageRequestHeaders` 的宿主，Spotify 真实封面为了用代理必须反向 import Expressive Widget 文件。

**最小做法**：

- 新建 `state/online/online_image.dart`（或 `services/online_image.dart`），放入 `onlineCoverColorProvider` 与代理 URL/headers helper。
- `widgets/online_cover.dart` 只保留 `OnlineCover` Widget，并 import 新 helper。
- `skins/spotify_desktop/widgets/spotify_cover.dart` 改 import 新 helper；真实 Spotify 页面未接线前不急着动其他文件。

**收益**：消除跨皮肤反向 import，为以后接真实 Spotify 页面留出干净入口。

### 4.2 第二批：把当前已出现的页面内业务动作抽成 Controller

这些不必一次做完，按实际使用频率和修改需求排序：

| 位置 | 现状 | 最小拆法 |
|---|---|---|
| `mobile_online_login_page.dart` + `spotify_login_page.dart` | 两套重复的 QR 登录状态机直接调 Rust | 抽出 `OnlineQrLoginController`（会话、轮询、状态、错误），页面只按状态渲染二维码/成功/失败；移动端立即可用，Spotify 以后接真实页时复用 |
| `mobile_source_settings_page.dart` + `spotify_settings_page.dart` | 各自实现模式切换、退出登录、错误处理 | 复用 `ModeHostController.switchTo` + 在业务层提供 `logout`/账号状态方法；UI 只调用方法并显示结果 |
| `mobile_lx_sources_page.dart` | 页面直接调用 `rust_lx.*` 做导入/启停/排序 | 抽 `LxSourcesController`，页面只触发方法和展示列表状态 |
| `mobile_storage_settings_page.dart` | 页面直接调用缓存清理 Rust API | 放入现有 `cache_usage_service.dart` 或专门 Notifier |
| `online_daily_page.dart` | 页面直接调用创建歌单 API | 抽业务方法（可并入 online actions），页面只管创建中/成功状态 |
| `playlist_actions.dart` | 底部选择表单与远端/本地歌单修改接口混在一起 | 把“修改远端歌单 / 创建本地歌单 / 添加曲目”拆成纯业务函数；`showAddToPlaylistSheet` 保留为 UI 编排函数 |

原则：**只拆当前正在维护的 Android/移动端和即将接线的真实桌面页面；不改 Mock 壳的行为，旧桌面页不强制跟改。**

### 4.3 第三批：物理位置整理（可选、按功能顺手做）

如果希望代码目录也体现“业务 / UI”分离，可以逐步做以下搬迁，但**不要求一次完成**：

1. 先把 `playback_backend.dart` 移到 `core/playback/`（接口与实现归位）。
2. `widgets/player/` 中纯业务文件（`player_provider.dart`、`cover_provider.dart`、`lyric_provider.dart`、`playback_session_tracker.dart`、`playback_stats.dart`、`lx_track.dart`）按域迁到 `state/player/`；`playback_panel.dart`、`queue_panel.dart`、`lyrics_view.dart` 等 Widget 留在 `widgets/player/`。
3. `widgets/settings/` 中 Provider / Notifier / 持久化 / 服务（`online_provider.dart`、`favorites_provider.dart`、`mode_host.dart`、`persistence.dart` 等）按域迁到 `state/settings/`、`state/online/`；`appearance_settings.dart`、`content_settings.dart` 等页面组件留在 UI 目录。
4. `core/playback/laetibeat_audio_handler.dart`、`audio_focus_service.dart` 如果继续依赖 `player_provider`，可以视为“播放业务适配器”与播放业务放在同一层；`core` 只留引擎/平台实现。这个可以等处理播放相关需求时再动，不阻塞当前功能。
5. 页面目录里的纯业务文件（`library_refresh.dart`、`library_source_filter.dart`、`local_listen_footprint_provider.dart`、`online_home_content.dart` 私有 Provider）在修改对应页面时搬出。

迁移方式建议：

- 每个域一个独立提交，使用机械移动 + import 更新，不改逻辑；
- 可在旧路径暂时 `export` 新路径以减小 diff，稳定一个版本后再删除旧文件；
- 不做“一次性全量移动 162 个 Provider”。

### 4.4 后续可选（不是现在的前置条件）

- **轻量边界检查**：等 `state/` 有 3–5 个代表文件后，可以加一个简单测试/脚本，只拦截新增违规：`state/**` 不 import `material_*`/`pages/**`，`pages/**` 不新增 `SharedPreferences` 直接读写和 Rust 业务调用。不需要先写一套大而全的边界测试。
- **拆分 `online_provider.dart` / `player_provider.dart`**：如果后续修改其中某类功能（如登录、播放队列）时觉得定位困难，再按领域拆文件；不要以行数为目标。
- **旧桌面与未使用组件清理**：可以随时作为独立清理提交处理，但不属于业务/UI 分离的范围。
- **`playback_panel.dart → pages/mobile`**：等需要在另一个界面复用播放面板时，再把页面跳转改成回调或导航参数。

---

## 5. 明确不做的事（Do Not Do）

1. **不删除或替换 Spotify Mock**；保留预览能力，直到真实 Spotify 页面完成。
2. **不实现 `AppSkin v2`、`ResolvedSkin`、皮肤切换设置页**；当前没有这个产品需求。
3. **不把 `pages/mobile` / `pages/desktop` 迁进 `skins/expressive`**。
4. **不建立完整 `data/` + Repository 层**；Provider 内部调用 Rust API 可以继续用。
5. **不重写 `player_provider.dart` 的播放状态机**；`mpv_audio_kit` 迁移后的行为保持稳定。
6. **不为了“目录整洁”一次性移动所有 Provider / Widget**。
7. **不统一三套 Navigator，不重做导航架构**。
8. **不把旧桌面 `pages/desktop` 当成必须同步维护的代码**；它只是历史参考。

---

## 6. 建议实施顺序与验收

### 第一步（1–2 天，无行为风险）

- 主题设置状态从 UI 文件抽出，`MaterialYouThemeHost` 改传参；
- 搜索历史抽成一个控制器，移动端两个搜索 UI 接入；
- `lx_search_provider.dart` 的 UI helper 移出，`online_provider` 的 `onlineClearCache` 等从 `WidgetRef` 改成业务层方法（可分批）。

验收：

- `flutter analyze` 无新增问题；
- `flutter test` 全部通过；
- 搜索历史、主题切换、封面取色行为与修改前一致；
- `grep` 检查：`design/theme` 不再 import `widgets/player/cover_provider.dart` / `widgets/settings/appearance_color_settings.dart`。

### 第二步（按需，每次 0.5–1 天）

- 抽 `OnlineQrLoginController`，移动登录页接入；
- 抽 LX 音源管理、缓存清理、创建歌单等页面动作；
- 拆分 `playlist_actions.dart` 的业务函数与 UI 表单；
- 业务动作函数的 `WidgetRef` 参数清理完一轮。

验收：对应页面行为不变；新增/改动的 Controller 能单独写纯 Dart 测试（不依赖 Widget 测试）。

### 第三步（持续，顺手做）

- 把与本次修改相关的纯业务文件迁到 `state/`；
- 新功能一律把状态/业务动作放业务层，页面只渲染和转发意图；
- 可选加一个只检查新增违规的边界测试。

### 完成标准（够用即可）

- 业务 Provider / Controller 文件中不再出现 `BuildContext` / `WidgetRef` / material UI 组件 / 页面 import；
- 当前维护的 UI 页面不再直接读写 `SharedPreferences` 或直接调用业务变更型 Rust API；
- 同一业务逻辑（搜索历史、二维码登录、模式切换/退出）只有一个实现；
- Spotify Mock、旧桌面页、页面目录和导航结构**没有被强迫重构**；
- 全量测试继续通过，项目可以边做功能边整理，不需要停下来做大迁移。

---

## 附录：本次复审重点文件索引

| 主题 | 文件 |
|---|---|
| 主题反向依赖 | `lib/design/theme/material_you_theme_host.dart`、`lib/widgets/settings/appearance_color_settings.dart`、`lib/widgets/settings/color_palette_settings.dart`、`lib/skins/expressive/expressive_skin.dart` |
| 搜索历史重复 | `lib/pages/mobile/search/mobile_search_page.dart`、`lib/pages/mobile/search/mobile_search_inline_view.dart`、`lib/pages/mobile/search/search_models.dart`、`lib/skins/spotify_desktop/pages/spotify_search_page.dart` |
| 业务函数依赖 WidgetRef | `lib/widgets/settings/online_provider.dart`、`lib/widgets/settings/favorites_provider.dart`、`lib/widgets/playlist_provider.dart`、`lib/pages/mobile/library/library_refresh.dart` |
| 业务与 UI helper 混居 | `lib/widgets/player/lx_search_provider.dart`、`lib/widgets/settings/favorites_provider.dart` |
| 图片代理藏在封面 Widget | `lib/widgets/online_cover.dart`、`lib/skins/spotify_desktop/widgets/spotify_cover.dart` |
| 页面内业务动作 | `lib/pages/mobile/settings/online/mobile_online_login_page.dart`、`lib/skins/spotify_desktop/pages/spotify_login_page.dart`、`lib/pages/mobile/settings/sources/lx/mobile_lx_sources_page.dart`、`lib/pages/mobile/settings/storage/mobile_storage_settings_page.dart`、`lib/pages/mobile/home/online_daily_page.dart`、`lib/pages/mobile/library/playlists/playlist_actions.dart` |
| 页面内 Provider | `lib/pages/mobile/home/online_home_content.dart`、`lib/pages/mobile/library/library_source_filter.dart`、`lib/pages/mobile/library/widgets/library_detail_scaffold.dart`、`lib/pages/mobile/stats/local_listen_footprint_provider.dart` |
| 保留不动的预览/历史实现 | `lib/skins/spotify_desktop/mock/**`、`lib/pages/desktop/**`、`lib/pages/mobile/**`（不迁移目录） |
