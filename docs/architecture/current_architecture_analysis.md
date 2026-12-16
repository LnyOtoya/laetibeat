# Laetibeat 当前架构审查与多 Skin 架构规划

> 审查日期：2026-12-14  
> 审查对象：`laetibeat_flutter/lib`（Flutter 工程根：`laetibeat_flutter/`）  
> 代码基线：`main` @ `d7c09a6`，工作区仅有本文档的未跟踪变更  
> 审查方式：只读静态分析。逐目录扫描 274 个 Dart 文件、import 反向引用、Provider 定义位置、Skin/入口调用链，并执行 `flutter analyze` 与定向测试。  
> 结论性质：**本文档不包含任何代码修改，也不在本任务中执行修改。**

---

## 0. 一页式总结

### 0.1 当前处于什么阶段

当前项目**不是“单 UI + 换主题”阶段，也不是“已完成多 Skin”阶段**，而是处在：

> **“Skin 契约已建立、Expressive 仍是事实上的全局主体、Spotify 桌面存在真实版与 Mock 版两套实现且线上跑的是 Mock” 的过渡期。**

判断依据：

- `AppSkin` / `AppSkinRegistry` / `ui.skin` 持久化已经存在，`app_skin_test.dart` 通过。
- 但 `lib/app/app.dart` 不读取 `appSkinProvider`，而是按设备形态硬编码：
  - desktop → `spotifyDesktop`
  - mobile → `expressive`
- `lib/skins/expressive/` 只有 102 行，只负责宿主 `MaterialApp`、主题和路由，真正的 Expressive UI 仍在 `lib/pages/mobile`（77 文件 / 33,798 行）与 `lib/pages/desktop`（35 文件 / 5,656 行）。
- `lib/skins/spotify_desktop/` 有 21 文件 / 9,826 行，其中：
  - 真实数据版：`shell/spotify_shell.dart`（1,569 行）+ `pages/spotify_*`；
  - Mock 版：`mock/mock_shell.dart`（2,377 行）+ `mock_pages.dart`（1,112 行）+ `mock_widgets.dart`（860 行）+ `mock_data.dart`（426 行）；
  - **当前 App 实际挂载的是 Mock 版**（`spotify_desktop_skin.dart`）。
- 数据 Provider 共 **162 个顶层 Provider**，绝大多数位于 `lib/widgets`，没有独立数据层。
- `flutter analyze` 当前 **0 error / 0 warning**，仅有 info（主要是弃用提示）；`app_skin_test.dart`、`desktop_navigation_test.dart` 均通过。这是后续重构可用的基线。

### 0.2 最主要的三个架构问题

1. **Skin 选择没有真正接入 App，`ui.skin` 形同虚设**
   - `lib/app/skin/app_skin_provider.dart` 定义了 `appSkinProvider` 与 `setSkin()`，但生产代码没有消费；只有测试引用。
   - `lib/app/app.dart` 直接写死设备形态到皮肤。
   - `AppSkin` 接口没有声明“支持哪些设备形态”，即使现在接入用户设置，也无法安全判断某个 Skin 能否在当前设备运行。

2. **桌面端运行的是 Mock UI，真实 Spotify 桌面实现与 Expressive 桌面实现都不可达**
   - `SpotifyDesktopSkin.buildRoot` 构造的 `MaterialApp.home` 是 `const MockSpotifyShell()`；Mock 壳自带假曲目、假队列、假播放计时、假收藏，不读取 `playerProvider`。
   - 真实 `SpotifyShell` 没有任何引用，是死代码；它依赖的 `spotify_*` 页面同样不可达。
   - 旧 Expressive 桌面壳 `lib/pages/desktop/**` 也因入口硬编码永远无法在桌面端启动。
   - 结果：桌面端没有一条“真实数据 + 真实播放”的 UI 路径。

3. **“共享层”并不共享：数据、业务、Expressive UI 混在 `widgets` 与 `pages`**
   - 83 个文件直接 import `lib/src/rust/api`，其中 44 个是页面文件；页面直接做数据访问。
   - 只有 `LyricsRepository` 一个名义 Repository；没有 `repositories/`、`services/`、`data/`、`features/` 目录。
   - `lib/core/playback/**` 反向依赖 `lib/widgets/player/**`，`lib/design/theme/**` 反向依赖 `lib/widgets/**`。
   - `lib/widgets/player/playback_panel.dart`（UI）直接 import `lib/pages/mobile/**`，使 UI 组件无法脱离 Expressive 移动页复用。
   - Spotify 皮肤通过 `widgets/spotify_cover.dart → widgets/online_cover.dart` 反向依赖 Expressive UI 文件。

### 0.3 最优先的三件事

1. **先把 Skin 调度做对（Phase 0–2）**：给 `AppSkin` 增加 `supportedFormFactors`，让 `app.dart` 读取 `appSkinProvider`，并提供设置入口；没有这一步，后面所有 Skin 工作都没有“可切换”的验收方式。
2. **桌面端二选一并收敛（Phase 3）**：要么把 `SpotifyShell` 接通为真实桌面实现并删除/隔离 Mock，要么明确把 Mock 标记为 Demo 且不随正式构建发布。当前“真实代码死、Mock 代码活”是最危险的状态。
3. **抽出最小数据层，先解 `core ↔ widgets` 与 `design ↔ widgets` 的环（Phase 1）**：不需要一次搬完 162 个 Provider，先搬播放、设置持久化、主题色三类被跨层依赖的 Provider，并建立依赖规则与 lint/测试护栏。

### 0.4 是否需要大重构

**需要“分层重构”，不需要“推倒重写”。**

- 不需要：重写 UI、重写播放引擎、改 Rust 接口、改数据协议。
- 需要：重新划层（数据/业务/皮肤 UI）、把 Expressive 页面收进 `skins/expressive`、把 Skin 调度与导航契约补全、清理死代码。
- 建议节奏：**5 个阶段、渐进合并、每阶段可编译可回滚**。整体属于“很大”工作量，但可拆成 1 个“小”、1 个“中”、2 个“大”、1 个“很大”。

### 0.5 从哪里开始

从 **Phase 0（护栏）** 开始，第一批实际代码改动限定为：

1. `AppSkin` 增加能力声明（支持形态、导航入口、主题能力）；
2. `app.dart` 接入 `appSkinProvider`，保留现有硬编码作为“无持久化值时的默认”；
3. 补 3–4 个契约测试：桌面默认皮肤、移动默认皮肤、持久化皮肤优先、不支持组合回退；
4. 建立 import 边界检查（先只检查 `core` 不得 import `widgets/pages/skins`、`design` 不得 import `widgets`）。

这四步不改任何页面，风险最低，却能立刻把“多 Skin”从文档变成可验证行为。

---

## 1. 审查范围与方法

### 1.1 范围

| 范围 | 内容 |
|---|---|
| 代码 | `laetibeat_flutter/lib` 全部 274 个 Dart 文件 |
| 生成代码 | `lib/src/rust/**`（13 文件 / 15,860 行）、`lib/l10n/generated/**`（3 文件 / 4,840 行）仅作为依赖事实，不审查其内部 |
| 配置 | `pubspec.yaml`（依赖与资源）、`analysis_options.yaml` |
| 测试 | `laetibeat_flutter/test/**` 中与入口、导航、皮肤、设计系统相关的用例 |
| 既有文档 | `docs/ui-skins.md`、`docs/spotify-desktop-skin.md`、`docs/desktop-shell.md`、`docs/mode-pages.md`，仅作为“设计意图”，逐条与代码核对 |

### 1.2 方法

1. **全量文件清单**：`find lib -name '*.dart'` + 行数统计，得到目录规模。
2. **逐文件分类**：读取每个页面的类名、import、Provider 使用、路由注册方式。
3. **反向引用**：对页面类、Widget、Provider 做全库符号引用计数，识别死代码与真实入口。
4. **调用链追踪**：`main.dart → bootstrap.dart → LaetibeatApp → app.dart → skin registry → skin → pages`。
5. **依赖方向检查**：按目录统计 import 矩阵，重点找反向依赖与跨皮肤依赖。
6. **可编译性基线**：`flutter analyze --no-fatal-infos`、定向 `flutter test`。
7. **与既有文档对照**：把文档中的“应该”与代码中的“实际”并列，形成差距表。

### 1.3 统计基线

| 指标 | 数值 |
|---|---|
| Dart 文件总数 | 274 |
| 总行数 | 94,115 |
| 排除生成代码后 | 258 文件 / 73,415 行 |
| 顶层 Provider | 162 |
| 直接 import `src/rust/api` 的文件 | 83（其中页面 44） |
| 移动端页面文件 | 77（33,798 行） |
| 旧桌面 Expressive 页面文件 | 35（5,656 行） |
| Expressive 皮肤宿主 | 1 文件 / 102 行 |
| Spotify 桌面皮肤 | 21 文件 / 9,826 行 |
| 设计系统 `lib/design` | 33 文件 / 3,738 行 |
| `flutter analyze` | 0 error / 0 warning / 若干 info |

### 1.4 目录规模（按行数）

| 目录 | 文件数 | 行数 | 备注 |
|---|---:|---:|---|
| `lib/pages/mobile` | 77 | 33,798 | 事实上的 Expressive 主 UI |
| `lib/widgets` | 64 | 18,221 | 数据 Provider + 共享 UI + Expressive 组件混居 |
| `lib/skins/spotify_desktop` | 21 | 9,826 | 真实版 + Mock 版 |
| `lib/pages/desktop` | 35 | 5,656 | 旧 Expressive 桌面壳，不可达 |
| `lib/design` | 33 | 3,738 | Expressive 设计系统 |
| `lib/app` | 12 | 604 | 入口、模式、皮肤契约 |
| `lib/core` | 11 | 1,335 | 播放后端、窗口/目录服务 |
| `lib/skins/expressive` | 1 | 102 | 仅宿主 |
| `lib/shared` | 2 | 131 | 触觉反馈、底部安全区 |

> 关键观察：**皮肤层（`lib/skins`）只有 9,928 行，而“页面层”有 39,452 行**。这说明 UI 并没有真正按皮肤收拢，Skin 目前只是“外壳 + 主题”的薄封装。

---

## 2. 目录职责现状

### 2.1 目录职责表

| 目录 | 名义职责 | 实际职责 | 评价 |
|---|---|---|---|
| `lib/app` | 应用入口、全局模式、皮肤契约 | `main → bootstrap → LaetibeatApp`；`AppMode`、`AppLanguage`、`AppFormFactor`、`AppSkin` 契约与注册表 | 职责基本正确，但 `app.dart` 越权做了皮肤调度决策 |
| `lib/core` | 平台能力、播放后端、服务 | `mpv_audio_backend`、`audio_focus_service`、`laetibeat_audio_handler`、`window_service`、`directory_picker` | **反向依赖 `widgets/player`**，边界被破坏 |
| `lib/design` | Expressive 设计系统 | tokens、components、`MaterialYouThemeHost`、颜色算法 | 组件质量高，但 `theme` 反向依赖 `widgets`，且被移动端页面直接当业务组件使用 |
| `lib/shared` | 跨皮肤共享的小工具 | `AppHaptics`、`AppBottomInset` | 基本合理，但 `AppBottomInset` 是移动端语义，放在 shared 偏宽 |
| `lib/pages/mobile` | 移动端页面 | 77 个 Expressive 移动页面 + 少量业务逻辑（刷新、筛选、模型、Provider） | **皮肤与业务混杂最严重** |
| `lib/pages/desktop` | 桌面端页面 | 旧 M3 Expressive 桌面壳：侧栏、嵌套 Navigator、双栏页、在线页 | 当前不可达，是“历史资产 + 死代码”混合体 |
| `lib/widgets` | 可复用组件 | 162 个 Provider 中的大多数、播放控制器、设置持久化、Expressive 设置面板、封面缓存 | **实际是事实上的 data + domain + UI 层**，最需要拆分 |
| `lib/skins/expressive` | Expressive 皮肤 | 仅 `MaterialApp`、主题、locale、路由装配 | 名字是皮肤，实际只是“宿主” |
| `lib/skins/spotify_desktop` | Spotify 桌面皮肤 | 真实 Spotify 壳/页 + 完整 Mock UI + 独立 tokens/theme | 内部两套实现并存，入口选中 Mock |
| `lib/src/rust` | flutter_rust_bridge 生成代码 | 生成代码 | 不应手改 |
| `lib/l10n` | 本地化 | 生成代码 + arb | 正常 |

### 2.2 依赖方向现状（目录级）

实际存在的依赖方向（→ 表示 import）：

```
app        → core, design, skins, widgets, pages(间接)
core       → widgets/player            ← 反向
design     → widgets/player, widgets/settings ← 反向
shared     → 无业务依赖
pages/mobile → design, widgets, app, core, src/rust
pages/desktop → widgets, app, core, src/rust, pages/mobile（复用播放页/MiniPlayer）
widgets    → app, core, design, src/rust, pages/mobile（playback_panel）
skins/expressive → pages/mobile, pages/desktop, design, widgets, app
skins/spotify_desktop → widgets（含 online_cover）, app, src/rust；不 import design
```

**结论**：当前不是分层架构，而是“以 `widgets` 为事实中心、页面与皮肤互相引用”的网状结构。`widgets` 同时承担 data、domain、presentation 三种职责，是后续所有问题的根因。

### 2.3 与既有文档的偏差（先给结论）

| 文档说法 | 代码实际 | 偏差 |
|---|---|---|
| `docs/ui-skins.md`：皮肤可切换、`ui.skin` 持久化 | Provider 存在，但 `app.dart` 不读 | **未落地** |
| 桌面 Spotify 皮肤为正式桌面 UI | 入口挂 `MockSpotifyShell` | **文档描述的是真实版，运行时是 Mock** |
| Expressive 同时支持移动与桌面 | `ExpressiveSkin` 确实 import `DesktopApp` | 代码支持，但入口永远选不到 |
| 移动/桌面页面为两套独立 UI | 桌面壳复用 `mobile/player/*` 与一个移动登录页 | **并非完全独立** |
| 数据与 UI 分层 | 无 data/repository 层，页面直连 Rust API | **未落地** |

这些偏差不展开争论，后续章节以代码为准逐项给出证据。

### 2.4 关键外部依赖及其架构影响

| 依赖 | 版本 | 用途 | 架构影响 |
|---|---|---|---|
| `flutter_riverpod` | ^3.0.0 | 状态管理与依赖注入 | 162 个顶层 Provider 的事实基础；也是“Provider 放哪一层”问题的来源 |
| `material_3_expressive` | 1.2.3 | Expressive 组件与主题 | 70/77 移动文件、28/35 旧桌面文件直接 import；皮肤难以替换 |
| `material_ui` | 1.11.1 | Material 基础组件 | 两个皮肤各自构造 `MaterialApp` 时使用 |
| `m3e_core` | 1.1.5 | Expressive 主题核心 | `MaterialYouThemeHost` 的底层依赖 |
| `dynamic_color` / `material_color_utilities` | ^2.1.0 / ^0.13.0 | Material You 动态色 | 主题链路的核心能力 |
| `flutter_rust_bridge` | 2.13.0 | Rust 绑定 | 生成 `lib/src/rust/**`；83 个文件直接 import，是“无数据层”的直接原因 |
| `audio_service` / `audio_service_mpris` | ^0.18.19 / ^0.2.1 | 系统媒体会话 | `LaetibeatAudioHandler` 依赖播放 Provider，造成 core 反向依赖 |
| `mpv_audio_kit` | ^0.8.1 | 播放后端 | `MpvAudioBackend` 被注入 `playbackBackendProvider` |
| `shared_preferences` | ^2.5.6 | 设置/快照持久化 | 5 个页面直接读写；键规则散落 |

补充：

- 没有路由包（`go_router` 等），导航完全手写：这正是三套 Navigator 语义并存的原因之一。
- 没有独立 DI 包，Riverpod 同时承担 DI；因此 Provider 的**定义位置**直接决定模块边界。
- 依赖本身没有错；问题在于依赖的**使用位置**：UI 页面直接消费底层 API/存储，跳过了中间层。

---

## 3. 页面全量清单与归属分类

### 3.1 分类口径

为后续迁移，给每个文件打一个“归属标签”。标签只描述**当前代码事实与目标归属**，不代表代码质量。

| 标签 | 含义 | 目标位置 |
|---|---|---|
| **A** | 业务/数据/模型，无皮肤依赖 | `lib/data` 或 `lib/features/*/domain` |
| **B** | Expressive 皮肤 UI | `lib/skins/expressive/**` |
| **C** | 旧 Expressive 桌面 UI（当前不可达） | 先保留，Phase 4 决定去留 |
| **D** | 皮肤无关的 UI 原语，可被多皮肤复用 | `lib/shared/ui` 或 `lib/design` 之外的 `lib/ui` |
| **E** | 死代码、空壳、未接入 | 删除或移入 `experimental/` |

### 3.2 页面层总览

| 区域 | 文件数 | 行数 | 主要标签 | 结论 |
|---|---:|---:|---|---|
| `pages/desktop` | 35 | 5,656 | C / E | 旧 M3 桌面壳，整体不可达；其中 4 个文件为死代码 |
| `pages/mobile` | 77 | 33,798 | B / A | Expressive 移动主 UI；夹带 7 个非 UI 文件 |
| `skins/expressive` | 1 | 102 | 宿主 | 只有 MaterialApp/主题/路由 |
| `skins/spotify_desktop` | 21 | 9,826 | 皮肤 | 真实版 + Mock 版并存 |
| `widgets` | 64 | 18,221 | A / B / D | 事实上的数据层 + 组件层 |

### 3.3 `lib/pages/desktop`（35 文件 / 5,656 行）

> 该目录是**旧 M3 Expressive 桌面壳**，不是 Spotify 皮肤的一部分。它 import `material_3_expressive`（28/35 文件），复用移动端 3 个文件（`mini_player_content.dart`、`mobile_playback_page.dart`、`mobile_online_login_page.dart`），且**不 import `lib/design`**。由于 `app.dart` 在桌面固定选 Spotify，该目录当前整条链路不可达。

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `desktop_app.dart` | 159 | C | 旧桌面壳根：标题栏 + 侧栏 + 内容区 |
| `desktop_navigation.dart` | 154 | C | `DesktopDestination` 枚举与桌面导航模型 |
| `desktop_title_bar.dart` | 107 | C | 窗口标题栏 |
| `home/desktop_home_page.dart` | 20 | C | 双栏首页（左内容/右播放） |
| `home/home_content.dart` | 39 | C | 首页内容装配 |
| `layout/two_pane_layout.dart` | 101 | D | 纯布局原语，无皮肤依赖，可复用 |
| `library/desktop_library_page.dart` | 75 | C | 媒体库双栏 |
| `online/desktop_netease_artist_page.dart` | 267 | C | 网易云歌手页（旧桌面） |
| `online/desktop_netease_followed_artists_page.dart` | 172 | C | 关注歌手 |
| `online/desktop_netease_home_page.dart` | 642 | C | 网易云首页 |
| `online/desktop_netease_library_page.dart` | 219 | C | 网易云媒体库 |
| `online/desktop_netease_liked_songs_page.dart` | 55 | C | 喜欢的歌曲 |
| `online/desktop_netease_recent_page.dart` | 227 | C | 最近播放 |
| `online/desktop_netease_search_page.dart` | 425 | C | 网易云搜索；直接读写 `SharedPreferences` |
| `online/desktop_online_collection_page.dart` | 315 | C | 在线合集 |
| `online/desktop_online_tracks_page.dart` | 233 | C | 在线曲目列表 |
| `player/desktop_playback_page.dart` | 52 | E | 无任何外部引用 |
| `player/device_panel.dart` | 242 | E | 无任何外部引用 |
| `player/player_right_pane.dart` | 111 | C | 桌面播放右栏，被首页/库/搜索复用 |
| `search/desktop_search_page.dart` | 32 | E | 未被引用；真实壳使用 `search_view.dart` |
| `search/search_view.dart` | 837 | C | 桌面搜索主视图；直接读 prefs |
| `settings/desktop_settings_page.dart` | 51 | C | 桌面设置壳 |
| `settings/settings_content.dart` | 31 | C | 设置分类 → 内容映射 |
| `settings/audio/desktop_audio_settings_page.dart` | 114 | C | 音频设置 |
| `settings/sources/desktop_source_settings_page.dart` | 268 | C | 音源设置 |
| `settings/storage/desktop_storage_settings_page.dart` | 159 | C | 存储设置 |
| `shell/desktop_content.dart` | 108 | C | 内容区，内部再开一个 `Navigator` |
| `shell/desktop_sidebar.dart` | 84 | C | 侧栏导航 |
| `shell/desktop_shell_controller.dart` | 150 | C | 桌面导航状态 Provider（定义在 pages 内） |
| `shell/desktop_placeholder_page.dart` | 61 | C | 占位页 |
| `shell/desktop_mini_player.dart` | 37 | C | 桌面 MiniPlayer |
| `shell/desktop_playback_dock.dart` | 21 | C | 播放 dock |
| `shell/desktop_resize_handle.dart` | 58 | D | 纯布局交互原语 |
| `chart_page.dart` | 14 | E | 空壳页，仅自引用 |
| `playlist_page.dart` | 14 | E | 空壳页，仅自引用 |

**要点**

- 该目录有三套导航语义：`DesktopDestination`、内容区嵌套 `Navigator`、以及页面内 `MaterialPageRoute`，与移动端 root Navigator 完全不同。
- 桌面设置页大量复用 `lib/widgets/settings/*`，说明“设置表单”本身接近皮肤无关；但外观设置的预览组件又依赖 Expressive 组件。
- 本表标 E 的共 5 个（`desktop_playback_page`、`device_panel`、`desktop_search_page`、`chart_page`、`playlist_page`），均可零风险删除。

### 3.4 `lib/pages/mobile`（77 文件 / 33,798 行）

> 该目录**整体属于 Expressive**：70/77 文件 import `material_3_expressive`，44/77 文件 import `lib/design`。但其中 7 个文件不 import M3E，且有一部分根本不是 UI（业务控制器、模型、Provider）。这是“皮肤目录”与“业务目录”混用的直接证据。

#### 3.4.1 Shell 与导航（3 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `mobile_app.dart` | 395 | B | `MobileShell` / `MobileShellPage` / `mobileOnGenerateRoute`；3 个一级 tab |
| `mobile_navigation.dart` | 538 | B | 选中目的地、搜索聚焦、滚动控制器、`MobileNavigatorObserver`；并含最近/一起听页面 |
| `routes.dart` | 37 | B | 移动路由名常量与生成函数 |

#### 3.4.2 首页（8 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `home/mobile_home_page.dart` | 42 | B | 首页入口 |
| `home/mobile_home_content.dart` | 994 | B | 首页主体；内部有 `DiscoveryPage` 等装配 |
| `home/online_home_content.dart` | 2,765 | B | 在线首页主体；**内部定义多个私有 Provider** |
| `home/discovery_page.dart` | 186 | B | 发现页（已从一级导航移除，仍在首页内使用） |
| `home/online_daily_page.dart` | 96 | B | 每日推荐 |
| `home/widgets/mobile_daily_section.dart` | 512 | B | 每日推荐区块 |
| `home/widgets/mobile_welcome_section.dart` | 69 | B | 欢迎区块 |
| `home/widgets/mobile_home_constants.dart` | 5 | A | 纯常量 |

#### 3.4.3 媒体库（37 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `library/mobile_library_page.dart` | 740 | B | 媒体库一级页；按来源切换视图 |
| `library/mobile_library_subpages.dart` | 181 | B | 歌曲/专辑子页包装 |
| `library/library_refresh.dart` | 43 | **A** | 刷新控制器逻辑，无 Widget |
| `library/library_source_filter.dart` | 29 | **A** | 来源筛选 Provider，无 Widget |
| `library/subsonic_songs_page.dart` | 357 | B | Subsonic 歌曲页 |
| `library/views/albums_library_view.dart` | 338 | B | 专辑视图 |
| `library/views/artists_library_view.dart` | 339 | B | 歌手视图 |
| `library/views/playlists_library_view.dart` | 429 | B | 歌单视图 |
| `library/views/songs_library_view.dart` | 469 | B | 歌曲视图 |
| `library/widgets/collection_widgets.dart` | 315 | B | 合集类组件 |
| `library/widgets/library_detail_scaffold.dart` | 602 | B | 详情脚手架；**定义 `detailCoverColorProvider`** |
| `library/widgets/library_source_badge.dart` | 40 | B | 来源徽标 |
| `library/widgets/song_sort_sheet.dart` | 84 | B | 排序面板 |
| `library/albums/album_detail_page.dart` | 150 | B | 专辑详情入口 |
| `library/albums/album_detail_scaffold.dart` | 317 | B | 专辑详情脚手架 |
| `library/albums/local_album_detail_page.dart` | 111 | B | 本地专辑详情 |
| `library/artists/artist_detail_page.dart` | 216 | B | 歌手详情入口 |
| `library/artists/artist_detail_scaffold.dart` | 530 | B | 歌手详情脚手架 |
| `library/artists/artist_subpages.dart` | 204 | B | 歌手子页 |
| `library/artists/local_artist_detail_page.dart` | 151 | B | 本地歌手详情 |
| `library/playlists/local_playlist_detail_page.dart` | 354 | B | 本地歌单详情 |
| `library/playlists/lx_playlist_preview_page.dart` | 371 | B | 音源歌单预览 |
| `library/playlists/playlist_actions.dart` | 194 | **A** | 歌单变更/对话框业务流程，无页面骨架 |
| `library/playlists/playlist_cover.dart` | 116 | B | 歌单封面渲染 |
| `library/playlists/playlist_detail_scaffold.dart` | 319 | B | 歌单详情脚手架 |
| `library/playlists/playlist_dialogs.dart` | 100 | B | 歌单对话框 |
| `library/playlists/remote_playlist_detail_page.dart` | 327 | B | 远程歌单详情 |
| `library/online/online_artist_page.dart` | 1,370 | B | 在线歌手 |
| `library/online/online_detail_pages.dart` | 4,394 | B | 在线详情页集合（超大文件） |
| `library/online/online_fans_page.dart` | 326 | B | 粉丝列表 |
| `library/online/online_follows_page.dart` | 910 | B | 关注列表 |
| `library/online/online_level_page.dart` | 281 | B | 等级页 |
| `library/online/online_sheet_page.dart` | 138 | B | 歌单页 |
| `library/online/online_song_wiki_page.dart` | 802 | B | 歌曲百科 |
| `library/online/online_style_page.dart` | 226 | B | 风格页 |
| `library/online/online_user_page.dart` | 1,070 | B | 用户主页 |
| `library/online/online_widgets.dart` | 56 | B | 在线组件 |

#### 3.4.4 搜索（4 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `search/mobile_search_page.dart` | 2,076 | B | 搜索一级页；直接读写 prefs |
| `search/mobile_search_inline_view.dart` | 210 | B | 内联搜索视图（被 TabBar 形态使用） |
| `search/search_models.dart` | 36 | **A** | 搜索历史键与模型 |
| `search/search_source_chip.dart` | 57 | B | 来源 chip |

#### 3.4.5 播放器（4 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `player/mobile_playback_page.dart` | 47 | B | 全屏播放页；**被旧桌面页复用** |
| `player/player_surface.dart` | 509 | B | 播放器表面 |
| `player/mini_player.dart` | 147 | B | 移动 MiniPlayer 外壳 |
| `player/mini_player_content.dart` | 481 | B | MiniPlayer 内容；**被旧桌面复用** |

#### 3.4.6 设置（14 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `settings/mobile_settings_page.dart` | 218 | B | 设置一级页 |
| `settings/mobile_settings_section.dart` | 100 | B | 设置分区 |
| `settings/about/mobile_about_settings_page.dart` | 32 | B | 关于 |
| `settings/appearance/mobile_appearance_settings_page.dart` | 268 | B | 外观设置 |
| `settings/appearance/mobile_color_mapping_page.dart` | 207 | B | 颜色映射 |
| `settings/appearance/cover_shape_dialog.dart` | 133 | B | 封面形状 |
| `settings/audio/mobile_audio_settings_page.dart` | 269 | B | 音频设置 |
| `settings/content/mobile_content_settings_page.dart` | 583 | B | 内容设置 |
| `settings/online/mobile_online_login_page.dart` | 305 | B | 在线账号登录 |
| `settings/sources/mobile_source_settings_page.dart` | 506 | B | 音源设置 |
| `settings/sources/mobile_music_sources_page.dart` | 52 | B | 音乐来源 |
| `settings/sources/lx/mobile_lx_sources_page.dart` | 547 | B | LX 音源 |
| `settings/sources/opensubsonic/mobile_opensubsonic_config_page.dart` | 522 | B | OpenSubsonic 配置 |
| `settings/storage/mobile_storage_settings_page.dart` | 744 | B | 存储设置 |

#### 3.4.7 统计（4 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `stats/mobile_stats_page.dart` | 52 | B | 统计入口 |
| `stats/online_listen_footprint_page.dart` | 2,336 | B | 在线听歌足迹（超大文件） |
| `stats/local_listen_footprint_provider.dart` | 105 | **A** | 本机听歌足迹 Provider + 模型 |
| `stats/widgets/mobile_history_section.dart` | 186 | B | 历史区块 |

#### 3.4.8 移动通用组件（3 文件）

| 文件 | 行 | 标签 | 说明 |
|---|---:|---|---|
| `widgets/mobile_app_bar.dart` | 39 | B | 移动 AppBar |
| `widgets/mobile_large_subpage_app_bar.dart` | 244 | B | 大标题子页 AppBar |
| `widgets/mobile_search_bar.dart` | 149 | B | 搜索框 |

#### 3.4.9 移动端页面结论

- **B 类占绝对多数（约 71/77）**：它们使用了 `lib/design` 或 `material_3_expressive`，应整体迁入 `skins/expressive`。
- **A 类 6 个文件**（`library_refresh`、`library_source_filter`、`search_models`、`local_listen_footprint_provider`、`playlist_actions`、`mobile_home_constants`），外加 `mobile_navigation` 中的导航 Provider 部分，必须先从页面目录抽出，否则“移动页面迁入皮肤”会连带把业务逻辑锁进皮肤。
- **跨壳复用 2 个**：`mobile_playback_page.dart`、`mini_player_content.dart` 被 `pages/desktop` import。迁移时必须先复制/上提为共享组件，不能直接移动。
- **超大文件**：`online_detail_pages.dart`（4,394）、`online_home_content.dart`（2,765）、`online_listen_footprint_page.dart`（2,336）、`mobile_search_page.dart`（2,076）。它们内部同时包含数据请求、状态与 UI，是 Phase 1 拆分的重点，不建议在 Phase 3 之前动。

---

## 4. Widget 层分类与真实职责

### 4.1 总体判断

`lib/widgets` 是当前架构的“事实中心”，64 个文件 / 18,221 行，同时包含：

- **数据层**：播放控制、封面、歌词、歌单、推荐、远程浏览、在线账号、本地库、Subsonic、设置持久化；
- **领域逻辑**：模式切换、播放会话统计、缓存清理；
- **Expressive 表现层**：播放面板、队列、歌词、设置表单；
- **皮肤无关组件候选**：`album_card`、`library_browser`、`remote_library_view` 等，但仍依赖 `lib/design`。

因此不能把 `widgets` 整体视为“共享组件层”。迁移时必须按文件而不是按目录处理。

### 4.2 按职责分类

#### A. 数据 / 领域逻辑（应迁出 `widgets`）

| 文件 | 行 | 关键事实 |
|---|---:|---|
| `player/player_provider.dart` | 1,493 | 核心播放控制器；依赖 `recommendation_provider` 与多个设置 Provider |
| `player/playback_backend.dart` | 140 | 播放后端抽象；被 `lib/core` 反向依赖 |
| `player/playback_session_tracker.dart` | 207 | 播放会话统计 |
| `player/playback_stats.dart` | 137 | 统计 Provider |
| `player/cover_provider.dart` | 450 | 封面 Provider；被 `design/theme` 反向依赖 |
| `player/cover_color.dart` | 240 | 封面取色 |
| `player/lyric_provider.dart` | 439 | 歌词获取 + `LyricsRepository`（全库唯一 Repository） |
| `player/lx_search_provider.dart` | 320 | LX 搜索；**import `material_3_expressive` 仅为 Snackbar** |
| `player/lx_track.dart` | 90 | LX 曲目模型 |
| `playlist_provider.dart` | 181 | 本地/远程歌单 Provider |
| `recommendation_provider.dart` | 680 | 推荐 Provider；被播放控制器依赖 |
| `remote_browser_provider.dart` | 151 | 远程浏览 Provider |
| `settings/online_provider.dart` | **2,444** | 在线账号 + 模型 + HTTP + 53 个 Provider，单文件最大业务文件 |
| `settings/music_library_provider.dart` | 537 | 本地音乐库状态机 |
| `settings/subsonic_provider.dart` | 411 | Subsonic 配置与状态 |
| `settings/remote_sync_provider.dart` | 260 | 远程同步 |
| `settings/persistence.dart` | 457 | SharedPreferences Provider 与键；被 `app/app_mode.dart`、`app/app_locale.dart` 依赖 |
| `settings/mode_host.dart` | 394 | 模式宿主；**依赖 `player_provider`** |
| `settings/mode_runtime.dart` | 31 | 模式运行态 |
| `settings/favorites_provider.dart` | 213 | 收藏 |
| `settings/app_info_provider.dart` | 13 | 应用信息 |
| `settings/cache_usage_service.dart` | 262 | 缓存统计/清理 |
| `settings/settings_provider.dart` | 62 | 设置页状态 |
| `cache/cover_cache.dart` | 266 | 封面磁盘缓存 |
| `app_update/app_update_service.dart` | 118 | 更新检查服务 |

#### B. Expressive 表现层（应迁入 `skins/expressive`）

| 文件 | 行 | 关键事实 |
|---|---:|---|
| `player/playback_panel.dart` | 1,273 | **import `pages/mobile/**`**，UI 依赖页面层，跨皮肤复用被阻断 |
| `player/queue_panel.dart` | 241 | 队列 UI |
| `player/lyrics_view.dart` | 383 | 歌词 UI |
| `player/lyrics_search_dialog.dart` | 400 | 歌词搜索对话框 |
| `player/player_error_listener.dart` | 44 | 错误提示 UI |
| `player/squish_button_row.dart` | 328 | Expressive 按钮组 |
| `player/squish_button_pair.dart` | 256 | **无引用，死代码** |
| `album_card.dart` | 102 | 专辑卡片（依赖设计系统） |
| `selectable_card_list.dart` | 112 | **无引用，死代码** |
| `library_browser.dart` | 739 | 媒体库浏览器（旧桌面也在用） |
| `remote_library_view.dart` | 345 | 远程库视图 |
| `daily_section.dart` | 195 | 每日推荐 |
| `recent_section.dart` | 173 | 最近播放 |
| `history_section.dart` | 189 | 历史 |
| `welcome_section.dart` | 294 | 欢迎页区块 |
| `online_cover.dart` | 110 | 在线封面 + **图片代理 Provider**；被 Spotify 皮肤反向 import |
| `app_update/app_update_dialog.dart` | 101 | 更新对话框 |
| `settings/about_settings.dart` | 289 | 关于 |
| `settings/appearance_settings.dart` | 193 | 外观 |
| `settings/appearance_color_settings.dart` | 172 | 外观颜色；**定义 Provider** |
| `settings/color_palette_settings.dart` | 71 | 调色板；定义 Provider |
| `settings/cover_shape_settings.dart` | 68 | 封面形状；定义 Provider |
| `settings/display_settings.dart` | 53 | 显示；定义 Provider |
| `settings/download_settings.dart` | 56 | 下载；定义 Provider |
| `settings/equalizer_settings.dart` | 188 | 均衡器；定义 Provider |
| `settings/fade_settings.dart` | 94 | 淡入淡出 |
| `settings/lyrics_settings.dart` | 158 | 歌词设置 |
| `settings/song_sort_settings.dart` | 128 | 排序设置 |
| `settings/song_source_settings.dart` | 46 | 音源设置 |
| `settings/online_settings.dart` | 104 | 在线设置；定义 Provider |
| `settings/content_settings.dart` | 439 | 内容设置 |
| `settings/lx_settings.dart` | 35 | LX 设置 |
| `settings/settings_pane.dart` | 76 | 设置面板骨架 |
| `settings/settings_section.dart` | 123 | 设置分区 |
| `settings/subsonic_connection_sheet.dart` | 404 | Subsonic 连接表单 |
| `settings/audio_output_settings.dart` | 56 | **无引用，死代码** |
| `settings/library_settings.dart` | 60 | **无引用，死代码** |
| `settings/notifications_settings.dart` | 53 | **无引用，死代码** |
| `settings/playback_settings.dart` | 65 | **无引用，死代码** |

### 4.3 Widget 层的关键结论

1. **两套“共享”组件都不共享**
   - `library_browser.dart` 被移动端和旧桌面同时使用，是事实上的共享 UI；但它依赖 Expressive 设计系统，Spotify 皮肤无法用。
   - `album_card`、`remote_library_view` 同理。
   - 结论：需要新建一个**不依赖具体皮肤 token** 的 `lib/ui`（或 `lib/shared/ui`）层，只放“结构/交互”组件，颜色/圆角/字体通过参数或主题扩展注入。

2. **Provider 定义位置高度分散**
   - `settings/online_provider.dart` 单文件 53 个 Provider；
   - `appearance_color_settings.dart`、`color_palette_settings.dart`、`cover_shape_settings.dart`、`display_settings.dart`、`download_settings.dart`、`equalizer_settings.dart`、`online_settings.dart`、`song_sort_settings.dart`、`song_source_settings.dart` 这些**UI 文件里定义主题/设置 Provider**；
   - `pages/mobile/home/online_home_content.dart`、`pages/mobile/library/library_source_filter.dart`、`pages/mobile/library/widgets/library_detail_scaffold.dart`、`pages/mobile/stats/local_listen_footprint_provider.dart`、`pages/desktop/shell/desktop_shell_controller.dart` 在页面层定义 Provider。
   - 后果：任何皮肤想复用这些状态，都必须 import 另一个皮肤的页面文件。

3. **死代码比例不小**
   - 明确无引用：`squish_button_pair.dart`、`selectable_card_list.dart`、`audio_output_settings.dart`、`library_settings.dart`、`notifications_settings.dart`、`playback_settings.dart`、`app/theme/app_theme.dart`（`AppThemeFactory` 0 引用）。
   - 页面层死代码：`pages/desktop/chart_page.dart`、`playlist_page.dart`、`desktop_playback_page.dart`、`device_panel.dart`、`desktop_search_page.dart`。
   - 设计系统组件 `AppArtwork`、`AppMediaRow` 仅在 `design_system_smoke_test.dart` 中被引用，生产代码未使用；`AppMediaTile` 无任何使用（仅被 `components.dart` barrel 导出）。`AppPageBody` 本身不死的，但它只被 `AppScaffold` 使用，而 `AppScaffold` 只覆盖 2 个页面。整体属于“部分采纳、部分闲置”的组件债。

4. **`flutter analyze` 干净是假象**
   - 0 error/0 warning 只说明类型正确，不说明分层正确。当前架构问题全部是“能编译的耦合”。

---

## 5. Skin 现状

### 5.1 Skin 契约

| 文件 | 内容 |
|---|---|
| `app/skin/app_skin.dart` | `enum AppSkinId { expressive, spotifyDesktop }`；`label`/`description`；`AppSkin` 接口：`id`、`buildRoot(context, ref)` |
| `app/skin/app_skin_registry.dart` | `Map<AppSkinId, AppSkin>`；`skinFor(id)` 用穷尽 switch，没有未知分支；未知字符串在 `AppSkinId.fromName` 回退 `expressive` |
| `app/skin/app_skin_provider.dart` | `appSkinProvider`，读写 `SharedPreferences` 键 `ui.skin`；`setSkin()` |
| `app/app.dart` | **不读 Provider**，按 `AppFormFactor` 直接选 `AppSkinId` |

`AppSkin` 当前只有两个能力：声明 id、返回一个 Widget。**没有声明支持的设备形态、支持的导航入口、主题能力、数据能力**。这是“无法安全切换”的根本原因。

### 5.2 Expressive Skin

- 文件：`skins/expressive/expressive_skin.dart`（102 行）。
- 职责：
  - 构造 `MaterialApp`（title、theme、locale、localizations、home）；
  - 读取 `appThemeModeProvider`、`appColorSourceProvider`、`colorPaletteStyleProvider`、`appThemeIntensityProvider`、`amoledThemeProvider`；
  - 通过 `MaterialYouThemeHost` 产出 `M3ETheme` + Material `Theme`；
  - `home` 按 `AppFormFactor` 选择 `MobileShellPage` 或 `DesktopApp`；移动端再用 `builder` 把内容包进 `MobileShell`。
- 事实：
  - 它 import 了 `pages/desktop/desktop_app.dart`，所以 **Expressive 桌面在代码层是存在的**；
  - 但 `app.dart` 在桌面永远选 Spotify，`ExpressiveSkin` 的桌面分支不可达；
  - 移动端的 77 个页面并不在 `skins/expressive` 内，皮肤目录只有宿主。
- 评价：**这是一个“主题宿主”，不是完整皮肤**。它证明了 Expressive 可以作为皮肤存在，但没有完成页面收拢。

### 5.3 Spotify Desktop Skin

#### 5.3.1 入口与真实实现

- `spotify_desktop_skin.dart`（30 行）：`buildRoot()` 自己构造 `MaterialApp`（`SpotifyTheme.data`、固定 `ThemeMode.dark`），`home` 是 `const MockSpotifyShell()`。
- 真实实现 `shell/spotify_shell.dart`（1,569 行）：
  - 自带 `GlobalKey<NavigatorState>` 主 Navigator；
  - 顶部栏、窗口控制、侧栏、主面板；
  - 导航到 `SpotifyHomeView`、`SpotifySearchPage`、`SpotifySettingsPage`、`SpotifyCollectionPage`、`SpotifyFullscreenPage`；
  - 使用 `player_provider`、在线 Provider、共享设置 Provider。
- **反向引用检查**：`SpotifyShell` 与 `spotify_*` 页面在全库无外部引用，只有彼此引用。即：**真实桌面 UI 是死代码**。

#### 5.3.2 Mock 实现

- `mock/mock_shell.dart`（2,377）、`mock_pages.dart`（1,112）、`mock_widgets.dart`（860）、`mock_data.dart`（426）。
- 特征：
  - 假曲目、假专辑、假队列、假播放进度；
  - 自带计时器推进“播放”；
  - 不读取 `playerProvider`，不触发 Rust 播放；
  - 无测试引用（`MockSpotifyShell`/`SpotifyShell` 均无测试）。
- 风险：**用户看到的桌面播放是演示，不是真实能力**；一旦发布，属于功能性问题，不只是架构问题。

#### 5.3.3 Spotify 皮肤的主题与导航

- 主题：`spotify_theme.dart` + `spotify_tokens.dart`，固定深色，**完全忽略** `appThemeModeProvider`、调色板、AMOLED 等设置。
- 导航：独立 Navigator，与移动端 root Navigator 语义不同；没有统一的 route 表，页面内直接 `MaterialPageRoute`。
- 设置：`spotify_settings_page.dart` 自己实现模式切换，登录硬编码 `source: 'netease'`，`AppMode.qq` 被禁用，模式描述写死；与移动端设置页是两套逻辑。
- 数据：真实页面通过 Provider 访问 Rust API；Mock 页面访问 `mock_data`。两套页面的数据契约不一致。

### 5.4 皮肤能力对照

| 维度 | Expressive | Spotify Desktop | 是否共享 |
|---|---|---|---|
| 设备形态 | 移动 + 桌面（桌面不可达） | 仅桌面 | 否 |
| 页面来源 | `pages/mobile` + `pages/desktop` | `skins/spotify_desktop/pages` + mock | 否 |
| 设计系统 | `lib/design` + `material_3_expressive` | 自有 tokens/theme | 否 |
| 主题设置 | 完整接入 | 完全不接入 | 否 |
| 导航 | 移动 root Navigator；桌面嵌套 Navigator | 自有 Navigator | 否 |
| 播放 | 真实 `playerProvider` | 真实页用 `playerProvider`；Mock 页用假数据 | 部分 |
| 在线账号 | 移动登录页 | 自有登录页（硬编码 netease） | 否 |
| 设置 | 移动设置页 / 桌面设置页 | 自有设置页 | 否 |
| 测试 | 有 shell/navigation/design 测试 | 无 | 否 |

### 5.5 Skin 层结论

1. **皮肤切换只有“契约”，没有“调度”**：`appSkinProvider` 未被生产代码读取。
2. **皮肤能力没有声明**：没有“此皮肤支持 mobile/desktop”的信息，无法做兼容性回退。
3. **皮肤边界被数据层穿透**：两个皮肤都直接依赖 `lib/widgets` 里的 Provider，而 Provider 又依赖 `lib/app` 和 `lib/core`，导致皮肤无法独立演进。
4. **Expressive 的“皮肤化”只完成 10%**：宿主完成，页面 0% 迁移。
5. **Spotify 的“真实化”完成度低于文档描述**：真实页面写完了，但没有接线。

---

## 6. 主题、Tokens 与设计系统

### 6.1 `lib/design` 结构

| 子目录 | 文件 | 内容 |
|---|---|---|
| `tokens/` | 9 | `app_color_tokens`、`app_typography_tokens`、`app_spacing_tokens`、`app_size_tokens`、`app_shape_tokens`、`app_motion_tokens`、`app_elevation_tokens`、`app_layout_tokens`、`app_breakpoints` |
| `components/artwork/` | 4 | `AppArtwork`、占位、形状、尺寸 |
| `components/feedback/` | 1 | `AppEmptyState` |
| `components/layout/` | 3 | `AppPageBody`、`AppScaffold`、`AppSectionHeader` |
| `components/media/` | 2 | `AppMediaRow`、`AppMediaTile` |
| `components/navigation/` | 4 | `AppBottomOverlay`、`AppFloatingNavBar`、`AppMorphingTabBar`（774 行）、`AppPageBar` |
| `components/surfaces/` | 1 | `AppSurface` |
| `components/text/` | 2 | `AppText`、`AppTextRole` |
| `theme/` | 5 | `app_theme`、`artwork_scheme_cache`、`material_you_color`（419）、`material_you_theme_host`（341）、`system_color_source` |

### 6.2 主题链路

当前 Expressive 主题链路：

```
appThemeModeProvider / appColorSourceProvider / colorPaletteStyleProvider
appThemeIntensityProvider / amoledThemeProvider
        │
        ▼
ExpressiveSkin.buildRoot
        │  MaterialApp(theme: base ThemeData, builder: ...)
        ▼
MaterialYouThemeHost
        │  读取 playbackCoverProvider（封面取色）；
        │  从 appearance_color_settings 引入 AppColorSource / AppColorPaletteStyle 类型
        ▼
M3ETheme + Material Theme
        │
        ▼
pages/mobile + pages/desktop
```

关键事实：

1. `MaterialYouThemeHost` 是主题正确性的核心，341 行，承担调色板生成、封面取色、AMOLED、强度、密度。
2. 它**反向 import** 了：
   - `lib/widgets/player/cover_provider.dart`
   - `lib/widgets/settings/appearance_color_settings.dart`
   这说明“设计系统”依赖“业务组件”，主题无法在无播放器/无设置的情况下独立使用。
3. 主题设置 Provider 定义在 UI 文件里（`appearance_color_settings.dart` 等），皮肤为了读主题必须 import 设置 UI 文件。
4. `ExpressiveSkin` 自己还构造了一层基础 `ThemeData`（seed + 字体），随后又被 `MaterialYouThemeHost` 覆盖/投影。两套主题入口并存，维护时需要同时改两处。
5. `lib/app/theme/app_theme.dart` 的 `AppThemeFactory` **0 引用**，是历史残留；`lib/design/theme/app_theme.dart` 才是设计系统入口。

### 6.3 三套视觉体系并存

| 体系 | 位置 | 使用范围 | 主题来源 |
|---|---|---|---|
| Expressive 设计系统 | `lib/design` + `material_3_expressive` | 44/77 移动页面、全部 Expressive 设置组件 | Material You + 用户设置 |
| 旧 M3 桌面 | `pages/desktop` + `material_3_expressive` | 28/35 桌面文件 | 同一 Material You 宿主（但不可达） |
| Spotify 自有 | `spotify_tokens.dart` + `spotify_theme.dart` | 21 个 Spotify 文件 | 固定深色，不读设置 |

补充事实：

- `pages/desktop` **0 个文件 import `lib/design`**，它直接用 `material_3_expressive` 的组件和自带样式；
- `skins/spotify_desktop` **0 个文件 import `lib/design`**，完全自绘；
- 移动端有 **70/77** 文件 import `material_3_expressive`，说明即使有 `lib/design`，底层仍大量直接使用第三方 Expressive 组件；
- 全库没有统一的“语义 token 层”来屏蔽皮肤差异：颜色、圆角、间距在三个体系里各写一套。

### 6.4 设计系统的真实使用度

- `AppMorphingTabBar` 有 6 个测试文件引用，是设计系统里测试覆盖最好的组件。
- `AppScaffold` 已被 `mobile_home_page.dart`、`mobile_library_page.dart` 使用；`AppEmptyState` 在 `mobile_home_content.dart`、`online_home_content.dart` 中大量使用；`AppPageBody` 由 `AppScaffold` 内部使用。说明**布局与空状态组件已被采纳**。
- `AppArtwork`、`AppMediaRow` 只在 `design_system_smoke_test.dart` 出现，生产代码未使用；`AppMediaTile` 无任何使用（仅被 barrel 导出）。属于“已建未用”的组件债。
- 但媒体卡片、导航、文本等组件仍未成为页面的事实标准，页面更多直接组合 `material_3_expressive`，造成“设计系统与页面样式双维护”。

### 6.5 主题层结论

1. Expressive 的主题能力完整，但被“反向依赖 + Provider 定义位置”绑死在业务上。
2. Spotify 完全绕过主题系统，是有意为之（固定品牌），但意味着“全局主题设置”对桌面无效，用户会感知为 bug。
3. 三套视觉体系没有共享的语义层，新增皮肤会继续复制第三套、第四套。
4. 目标不是“让所有皮肤共用一套颜色”，而是“共用一套**语义 token 契约**，各自提供值”。

---

## 7. 数据与业务逻辑现状

### 7.1 Provider 分布

全库 **162 个顶层 Provider**，主要集中在：

| 文件 | Provider 数 | 说明 |
|---|---:|---|
| `widgets/settings/online_provider.dart` | 53 | 在线账号、歌单、歌曲、搜索、登录态 |
| `widgets/recommendation_provider.dart` | 8 | 推荐流 |
| `widgets/settings/online_settings.dart` | 5 | 在线设置 |
| `widgets/settings/persistence.dart` | 4 | SharedPreferences 与设置键 |
| `widgets/player/player_provider.dart` | 1（核心） | 播放控制器，但内部状态极多 |
| 其余 | 91 | 分散在 `widgets/player`、`widgets/settings`、`pages`、`app`、`core` |

Provider 定义位置的问题：

- **页面层定义 Provider**：`pages/mobile/home/online_home_content.dart`（私有 FM Provider）、`pages/mobile/library/library_source_filter.dart`、`pages/mobile/library/widgets/library_detail_scaffold.dart`（`detailCoverColorProvider`）、`pages/mobile/stats/local_listen_footprint_provider.dart`、`pages/desktop/shell/desktop_shell_controller.dart`。
- **UI 文件定义主题/设置 Provider**：`appearance_color_settings.dart`、`color_palette_settings.dart`、`cover_shape_settings.dart`、`display_settings.dart`、`download_settings.dart`、`equalizer_settings.dart`、`online_settings.dart`、`song_sort_settings.dart`、`song_source_settings.dart`。
- **数据文件反向依赖 UI**：`lx_search_provider.dart` import `material_3_expressive` 只为了弹 Snackbar；`widgets/online_cover.dart` 同时是封面组件和图片代理 Provider 的宿主。

### 7.2 数据访问方式

| 方式 | 数量/位置 | 问题 |
|---|---|---|
| 页面直接 import `src/rust/api` | 83 文件，其中 44 页面 | 页面承担数据访问，无法换皮肤复用 |
| Provider 内直接调 Rust API | 大多数数据 Provider | 没有 Repository/Service 抽象，难测试、难缓存 |
| 页面直接读写 `SharedPreferences` | 5 个页面文件 | 键与序列化逻辑散落 |
| Mock 数据 | `skins/spotify_desktop/mock/mock_data.dart` | 与真实数据契约脱节 |
| Repository | 仅 `LyricsRepository`（`lyric_provider.dart`） | 孤例，未形成模式 |

页面直读 prefs 的文件：

- `pages/desktop/search/search_view.dart`
- `pages/desktop/shell/desktop_shell_controller.dart`
- `pages/desktop/online/desktop_netease_search_page.dart`
- `pages/mobile/search/mobile_search_inline_view.dart`
- `pages/mobile/search/mobile_search_page.dart`

### 7.3 典型重复实现

| 能力 | 重复位置 | 后果 |
|---|---|---|
| 搜索历史键 | `search_models.dart:36` 生成 `search.recent_queries.${mode.id}`；`spotify_search_page.dart:31` 与 `desktop_netease_search_page.dart:29` 各自硬编码 `search.recent_queries.netease` | 键规则三处维护，换模式/换皮肤易漂移 |
| 模式切换 | `ModeHostController`（`widgets/settings/mode_host.dart`）与 `spotify_settings_page._switchMode` 并行 | 两套副作用顺序，状态可能不一致 |
| 在线登录 | 移动 `mobile_online_login_page.dart` 与 Spotify `spotify_login_page.dart` | 登录流程/错误处理重复，且 Spotify 硬编码 `netease` |
| 模式描述 | `AppMode` 与 `spotify_settings_page._modeDescription` | 文案不一致（QQ“暂缓接入” vs 其他） |
| 封面 URL/代理 | `online_cover.dart`（Expressive）被 `spotify_cover.dart` 复用 | 跨皮肤反向依赖 |

### 7.4 播放链路

```
bootstrap
  └─ 注入 playbackBackendProvider → MpvAudioBackend
playerProvider (widgets/player)
  ├─ playbackBackendProvider (core/providers)
  ├─ recommendationProvider (widgets)
  ├─ 设置 Provider（音质、淡入淡出、均衡器…）
  └─ 状态通知 UI
core/playback
  ├─ laetibeat_audio_handler → widgets/player/{player,cover}_provider  ← 反向
  ├─ audio_focus_service    → widgets/player/{player,playback_backend} ← 反向
  └─ mpv_audio_backend      → widgets/player/playback_backend          ← 反向
```

问题：

- `core` 本应是“被依赖的底层”，现在依赖 `widgets`，导致无法在不引入 UI 层的情况下复用播放内核。
- `playbackBackendProvider` 放在 `core/providers`，却 import `widgets/player/playback_backend.dart`，抽象与实现位置倒置。
- `playerProvider` 是 1,493 行的 God Object，同时管队列、播放、模式、推荐、统计、错误。
- Mock Spotify 不进入这条链路，因此桌面“播放”是假的。

### 7.5 模式（AppMode）与数据

- `AppMode`：local / subsonic / netease / qq（qq 暂缓）。
- `ModeHostController` 管理模式运行时、切换副作用；依赖 `playerProvider`。
- 各模式的数据源分散：
  - local：`music_library_provider`；
  - subsonic：`subsonic_provider` + `subsonic_songs_page` 直连 Rust；
  - netease：`online_provider`（53 Provider）+ 页面直连 Rust；
  - qq：未接入。
- 没有统一的“音乐源接口”。新增模式需要同时改：`AppMode`、`ModeHost`、设置页、导航目的地、多个 Provider、多个页面。
- `AppMode.mobileDestinations` 与桌面导航（`DesktopDestination`、Spotify 侧栏）是三套独立定义，模式与导航的笛卡尔积没有统一模型。

### 7.6 数据层结论

1. **没有数据层，只有“Provider 集合”**。Repository/Service 缺失导致页面与 Rust API 强绑定。
2. **Provider 位置即架构**：Provider 放在哪个目录，决定了谁能复用它。当前放在 `widgets`/`pages`，等于把数据锁进 Expressive。
3. **重复逻辑已经产生真实漂移**（搜索键、模式切换、登录、文案）。
4. **Mock 数据是独立世界**，不验证真实契约，是最容易被误认为“已完成”的部分。

---

## 8. App 入口与 Skin 切换链路

### 8.1 启动链

```
lib/main.dart
  └─ bootstrap()
       ├─ 初始化窗口服务 / Rust / 统计库 / 歌单库 / 音乐库 / LX 存储
       ├─ 读取 SharedPreferences + 播放快照
       ├─ AudioService.init + MpvAudioBackend
       ├─ ProviderContainer(overrides: 形态、窗口、目录、播放后端、prefs…)
       ├─ runApp(UncontrolledProviderScope(child: LaetibeatApp))
       └─ 异步：ModeHost.startIfNeeded() / 缓存上限 / 高刷 / LX 预热
            └─ LaetibeatApp (app/app.dart)
                 ├─ watch(appFormFactorProvider)
                 ├─ 硬编码 skinId
                 ├─ watch(appSkinRegistryProvider).skinFor(skinId)
                 └─ KeyedSubtree(key: skinId, child: skin.buildRoot(...))
```

### 8.2 皮肤调度代码事实

`lib/app/app.dart` 的核心逻辑：

```dart
final formFactor = ref.watch(appFormFactorProvider);
final skinId = formFactor == AppFormFactor.desktop
    ? AppSkinId.spotifyDesktop
    : AppSkinId.expressive;
final skin = ref.watch(appSkinRegistryProvider).skinFor(skinId);
return KeyedSubtree(
  key: ValueKey<AppSkinId>(skinId),
  child: skin.buildRoot(context, ref),
);
```

事实：

- `appSkinProvider` **没有被 import，也没有被 watch**。
- `setSkin()` 没有任何调用方（除测试）。
- `ui.skin` 键只写不读（生产路径）。
- 皮肤切换没有 UI 入口；设置页没有“皮肤”选项。
- `KeyedSubtree` 以 skinId 为 key，意味着未来切换皮肤会重建整棵树（状态丢失）。这可以是预期行为，但需要明确。

### 8.3 为什么现在这样也能跑

- 桌面永远 Spotify + Mock，移动永远 Expressive，二者互不干扰，所以“硬编码”没有暴露问题。
- 一旦要支持“桌面也能用 Expressive”或“用户在桌面选 Expressive”，当前结构会立刻暴露：
  - `ExpressiveSkin` 桌面分支从未被运行过；
  - 桌面 Expressive 页面可能已有 bit rot；
  - 主题/导航/locale 只在 Expressive 内实现，Spotify 自己一套。

### 8.4 皮肤内部职责对比

| 职责 | ExpressiveSkin | SpotifyDesktopSkin |
|---|---|---|
| `MaterialApp` | 自建 | 自建 |
| 主题 | Material You + 用户设置 | 固定 `SpotifyTheme.data` |
| 本地化 | `AppLocalizations` + Global delegates | 无显式配置（依赖默认） |
| 移动/桌面分支 | 有（desktop → `DesktopApp`） | 仅桌面 |
| Navigator key | 移动 `mobileRootNavigatorKey` | 自有 `GlobalKey` |
| 路由表 | 移动 `mobileOnGenerateRoute`（子集） | 页面内 `MaterialPageRoute` |
| Shell | `MobileShell` / `DesktopApp` | `MockSpotifyShell` / `SpotifyShell` |
| 错误监听 | `PlayerErrorListener` | 无 |
| 数据 | 真实 Provider | 真实页 + Mock 页 |

### 8.5 导航现状

- 移动端：`MaterialApp.navigatorKey = mobileRootNavigatorKey`，`onGenerateRoute = mobileOnGenerateRoute`，`builder` 外包 `MobileShell`，`home = MobileShellPage`。
  - 但 `mobileOnGenerateRoute` 只覆盖一部分路由，很多页面仍用内联 `MaterialPageRoute` push。
  - `MobileNavigatorObserver` 负责部分状态同步。
- 旧桌面：`DesktopContent` 内部再开一个 `Navigator`，与 root Navigator 分离。
- Spotify：`SpotifyShell` 自带第三个 `GlobalKey<NavigatorState>`。
- 结论：**三个皮肤/壳有三套导航栈语义**。跨皮肤共享的“去某页”能力不存在。

### 8.6 入口层结论

1. 入口只做了“设备形态 → 皮肤”的硬编码映射，没有做“用户偏好 → 皮肤（带兼容性回退）”。
2. `AppSkin` 契约过窄（只有 id + buildRoot），无法表达能力。
3. 皮肤内部自建 `MaterialApp` 是合理的（各皮肤应有自己的主题/locale/导航），但**共享的 locale、错误处理、窗口服务**应有统一注入点。
4. 路由必须从“每个壳自己 push”升级为“共享 route 名 + 皮肤提供页面构建器”，否则跨皮肤导航永远不一致。

---

## 9. 依赖图

### 9.1 App → Skin → Pages / Widgets / Theme

```mermaid
flowchart TD
    Main["main.dart"] --> Bootstrap["app/bootstrap.dart"]
    Bootstrap --> App["LaetibeatApp<br/>app/app.dart"]
    App --> FF["appFormFactorProvider"]
    App --> Registry["AppSkinRegistry"]
    Registry --> Expressive["ExpressiveSkin<br/>102 行"]
    Registry --> Spotify["SpotifyDesktopSkin<br/>30 行"]

    Expressive --> M3E["MaterialApp + MaterialYouThemeHost"]
    Expressive --> MobileShell["MobileShell / MobileShellPage"]
    Expressive --> DesktopApp["DesktopApp（不可达）"]
    MobileShell --> MobilePages["pages/mobile<br/>77 文件 / 33,798 行"]
    DesktopApp --> DesktopPages["pages/desktop<br/>35 文件 / 5,656 行"]
    MobilePages --> Design["lib/design<br/>33 文件 / 3,738 行"]
    MobilePages --> Widgets["lib/widgets<br/>64 文件 / 18,221 行"]
    DesktopPages --> Widgets
    DesktopPages --> MobilePages

    Spotify --> MockShell["MockSpotifyShell（实际挂载）"]
    Spotify --> RealShell["SpotifyShell（死代码）"]
    MockShell --> MockData["mock_data / mock_pages / mock_widgets"]
    RealShell --> SpotifyPages["skins/spotify_desktop/pages"]
    SpotifyPages --> Widgets
    SpotifyPages --> SpotifyTokens["spotify_tokens / spotify_theme"]

    Widgets --> Design
    Widgets --> MobilePages
    Design --> Widgets
    Core["lib/core"] --> Widgets
```

> 图中最刺眼的两条边：`Widgets --> MobilePages`（`playback_panel.dart`）与 `Design --> Widgets`（`MaterialYouThemeHost`）。它们把“共享层”变成了“互相锁死层”。

### 9.2 数据流（当前，无 Repository 层）

```mermaid
flowchart LR
    subgraph Rust["Rust / flutter_rust_bridge"]
        API["src/rust/api/*"]
        Backend["mpv_audio_backend"]
    end

    subgraph Providers["Provider 集合（162 个）"]
        Online["online_provider<br/>53 providers"]
        Player["player_provider<br/>1,493 行"]
        Library["music_library_provider"]
        Subsonic["subsonic_provider"]
        Remote["remote_browser_provider"]
        Recommend["recommendation_provider"]
        Prefs["persistence / SharedPreferences"]
        PageProviders["页面内 Provider<br/>online_home_content / library_source_filter /<br/>library_detail_scaffold / local_listen_footprint"]
    end

    subgraph UI["UI"]
        Mobile["Expressive 移动页面"]
        Desktop["旧桌面页面"]
        Spotify["Spotify 页面"]
        Mock["Mock UI"]
    end

    API --> Online
    API --> Library
    API --> Subsonic
    API --> Remote
    API --> PageProviders
    API --> Player
    Backend --> Player
    Prefs --> Online
    Prefs --> Player
    Online --> Mobile
    Online --> Spotify
    Player --> Mobile
    Player --> Desktop
    Player --> Spotify
    Library --> Mobile
    Subsonic --> Mobile
    Remote --> Mobile
    Recommend --> Player
    PageProviders --> Mobile
    MockData --> Mock
```

> 数据流没有“收口”：同一个 Rust API 被 83 个文件直接引用；页面与 Provider 都可以直接访问数据；Mock 完全旁路真实数据。

### 9.3 反向依赖与层序倒置

```mermaid
flowchart TD
    subgraph ShouldBeLower["本应更低层"]
        Core["lib/core"]
        Design["lib/design"]
        App["lib/app"]
    end
    subgraph Business["业务 / UI"]
        WPlayer["widgets/player"]
        WSettings["widgets/settings"]
        MobilePages["pages/mobile"]
        SpotifyCover["spotify_cover"]
        OnlineCover["widgets/online_cover"]
        PlaybackPanel["widgets/playback_panel"]
    end

    Core --> WPlayer
    Design --> WPlayer
    Design --> WSettings
    App --> WSettings
    WPlayer --> WSettings
    WPlayer --> MobilePages
    PlaybackPanel --> MobilePages
    SpotifyCover --> OnlineCover
```

具体边：

| 反向依赖 | 证据 |
|---|---|
| `core/playback/audio_focus_service.dart` → `widgets/player/player_provider.dart` | import |
| `core/playback/laetibeat_audio_handler.dart` → `widgets/player/{cover,player}_provider.dart` | import |
| `core/playback/mpv_audio_backend.dart` → `widgets/player/playback_backend.dart` | import |
| `core/providers/playback_backend_provider.dart` → `widgets/player/playback_backend.dart` | import |
| `design/theme/material_you_theme_host.dart` → `widgets/player/cover_provider.dart`、`widgets/settings/appearance_color_settings.dart` | import |
| `app/app_mode.dart`、`app/app_locale.dart` → `widgets/settings/persistence.dart` | import |
| `widgets/settings/mode_host.dart` → `widgets/player/player_provider.dart` | import |
| `widgets/player/player_provider.dart` → `widgets/recommendation_provider.dart` + 设置 Provider | import |
| `widgets/player/playback_panel.dart` → `pages/mobile/**` | import |
| `skins/spotify_desktop/widgets/spotify_cover.dart` → `widgets/online_cover.dart` | import |

### 9.4 依赖图结论

- **依赖方向与职责方向相反**：越底层的目录越依赖上层 UI。
- **不存在可独立测试的业务核心**：想测播放要拉起 Riverpod + UI Provider。
- **皮肤无法独立**：任何皮肤都要 import `widgets`，而 `widgets` 又 import `pages/mobile`。
- 这三张图就是迁移计划的靶子：先切断红边，再搬目录。

---

## 10. 架构问题清单

> 严重度：**S1** 阻断多 Skin / 影响功能；**S2** 高维护成本 / 高风险；**S3** 债务 / 清理项。

### P1. Skin 调度未接线（S1）

- 证据：`app.dart` 硬编码；`appSkinProvider` 生产零引用；`setSkin()` 零调用；设置页无皮肤入口。
- 影响：`ui.skin` 是死配置；无法验证“多 Skin”；用户无法选择；换皮肤只能改代码。
- 根因：`AppSkin` 契约缺少能力声明，入口不敢接。

### P2. 桌面运行 Mock，真实实现是死代码（S1，功能问题）

- 证据：`SpotifyDesktopSkin.buildRoot` → `MockSpotifyShell`；`SpotifyShell` 全库无外部引用；Mock 不读 `playerProvider`。
- 影响：桌面端无法真实播放/收藏/搜索；真实 Spotify 页面无法回归；文档与产品行为不一致。
- 根因：桌面迁移“做到一半”，用 Mock 占位后没有收尾。

### P3. Skin 契约过窄（S1）

- 证据：`AppSkin` 只有 `id` + `buildRoot`；没有 `supportedFormFactors`、`capabilities`、路由/主题声明。
- 影响：无法安全回退（例如桌面选了仅移动的皮肤）；无法表达“此皮肤不支持主题设置/在线模式”。
- 根因：先有实现后有契约，契约按“能跑”设计而非“可组合”设计。

### P4. 页面没有按皮肤收拢（S1）

- 证据：`skins/expressive` 仅 102 行；33,798 行移动页面在 `pages/mobile`；5,656 行旧桌面页面在 `pages/desktop`。
- 影响：Expressive 不是真正皮肤；新增皮肤无法复用任何页面；页面迁移时业务逻辑会被一起锁进皮肤。
- 根因：目录按“设备”划分（mobile/desktop），而不是按“皮肤”划分。

### P5. 没有数据层，页面直连 Rust（S1）

- 证据：83 文件 import `src/rust/api`，44 个是页面；仅 1 个 `LyricsRepository`。
- 影响：页面不可复用、不可测试、换皮肤需重写数据逻辑；缓存/错误处理/重试散落。
- 根因：Riverpod Provider 被当作数据层，但 Provider 定义位置又在 UI 目录。

### P6. Provider 定义位置污染（S1）

- 证据：53 个 Provider 在 `online_provider.dart`；主题 Provider 在设置 UI 文件；导航 Provider 在 `mobile_navigation.dart`；封面色 Provider 在 `library_detail_scaffold.dart`；桌面导航 Provider 在 `pages/desktop/shell`。
- 影响：任何复用都要 import 另一个皮肤/页面；Provider 生命周期与 UI 生命周期耦合。
- 根因：缺少 `features/*/application` 或 `data` 目录约定。

### P7. `core` 反向依赖 `widgets`（S2）

- 证据：见 9.3 表。
- 影响：播放内核不可独立测试/复用；`core` 无法在无 Flutter UI 的环境使用；未来做后台/CLI 会被卡住。
- 根因：`playback_backend.dart` 抽象放在 `widgets/player`，`core` 只能反向 import。

### P8. `design` 反向依赖 `widgets`（S2）

- 证据：`MaterialYouThemeHost` → `cover_provider`、`appearance_color_settings`。
- 影响：设计系统不能独立 Storybook/测试；主题必须携带播放器状态；皮肤无法只依赖 design。
- 根因：封面取色与用户覆盖色没有被抽象为“主题输入”，直接读业务 Provider。

### P9. UI 跨层依赖页面（S2）

- 证据：`widgets/player/playback_panel.dart` → `pages/mobile/**`。
- 影响：播放面板无法在桌面/Spotify 复用；移动页面无法移动；测试需拉起页面。
- 根因：播放面板内部直接导航到移动页面（如歌词/队列/设置）。

### P10. 跨皮肤反向依赖（S2）

- 证据：`skins/spotify_desktop/widgets/spotify_cover.dart` → `widgets/online_cover.dart`（为拿图片代理 URL/headers）。
- 影响：Spotify 皮肤无法脱离 Expressive 组件；图片代理逻辑被藏在 UI 文件。
- 根因：图片代理 Provider 定义在 `online_cover.dart`，没有独立数据/服务模块。

### P11. 导航、主题、模式各有三套定义（S2）

- 导航：移动 root Navigator / 旧桌面嵌套 Navigator / Spotify 自有 Navigator。
- 主题：Expressive Material You / 旧桌面同宿主 / Spotify 固定主题。
- 模式入口：`AppMode.mobileDestinations` / `DesktopDestination` / Spotify 侧栏与设置页。
- 影响：新增页面/模式/皮肤要做 3 次；行为不一致；测试覆盖碎片化。
- 根因：没有共享的“路由契约 / 主题契约 / 模式能力契约”。

### P12. 死代码与“已建未用”（S3）

- 证据：
  - 无引用文件：`widgets/player/squish_button_pair.dart`、`widgets/selectable_card_list.dart`、`widgets/settings/{audio_output,library,notifications,playback}_settings.dart`、`app/theme/app_theme.dart`。
  - 无引用页面：`pages/desktop/{chart_page,playlist_page,desktop_playback_page,device_panel,desktop_search_page}.dart`。
  - 设计系统：`AppArtwork`/`AppMediaRow` 仅测试；`AppMediaTile` 无使用（仅 barrel 导出）。
  - 死壳：`SpotifyShell` + `spotify_*` 页面。
- 影响：阅读成本、误判“已实现”、重构时不敢删。
- 根因：缺少“未引用即删除”的例行清理与 CI 检查。

### P13. God Object 与超大文件（S2）

- 证据：`online_detail_pages.dart` 4,394 行；`online_home_content.dart` 2,765；`online_provider.dart` 2,444；`online_listen_footprint_page.dart` 2,336；`mobile_search_page.dart` 2,076；`spotify_shell.dart` 1,569；`player_provider.dart` 1,493。
- 影响：合并冲突、审查困难、测试不可能、迁移时无法安全切割。
- 根因：按“页面/功能”堆文件，没有按“职责”拆分。

### P14. 业务逻辑重复且已漂移（S2）

- 证据：搜索历史键 3 处；模式切换 2 套；登录 2 套；模式文案 2 套；歌单操作 2 套。
- 影响：修一个 bug 要改多处；用户在不同皮肤看到不同行为。
- 根因：皮肤复制页面时连业务一起复制。

### P15. 测试缺口（S2）

- 证据：`app_skin_test` 只测默认/回退；`desktop_navigation_test` 测旧桌面导航；无 `MockSpotifyShell`/`SpotifyShell` 测试；无“皮肤切换后仍可播放”测试；无依赖边界测试。
- 影响：重构没有安全网；Phase 3/4 风险不可控。
- 根因：测试围绕“能启动”，而不是“契约/边界”。

### 10.1 问题因果链

```
目录按设备划分（P4）
  → 皮肤只剩宿主（P4）
  → 皮肤契约按“能跑”设计（P3）
  → 入口不敢接用户选择（P1）
  → 桌面用 Mock 占位（P2）

Provider 放在 widgets/pages（P6）
  → 页面直连数据（P5）
  → core/design 反向依赖（P7/P8）
  → UI 跨层依赖页面（P9）
  → 跨皮肤反向依赖（P10）

没有共享契约（P11）
  → 复制页面时复制业务（P14）
  → 大文件与 God Object（P13）
  → 死代码不敢删（P12）
  → 测试只覆盖启动（P15）
```

**因此修复顺序必须是：先契约与护栏，再数据层，再皮肤收敛，最后搬页面。** 反过来做（先搬 3 万行页面）会把所有问题一起搬进新目录。

---

## 11. 目标架构

### 11.1 设计原则

1. **Skin 是表现层包**：拥有自己的 `MaterialApp`、主题、导航壳、页面；不拥有业务状态与数据访问。
2. **业务与皮肤正交**：`AppMode`（数据来源）× `AppFormFactor`（设备形态）× `AppSkin`（视觉/交互）是三个独立维度。任意组合应可启动或明确回退。
   - 皮肤不因设备形态被强制绑定：同一皮肤可声明支持 mobile + desktop，同一形态也可有多个皮肤。
   - `AppMode` 只决定数据源与导航目的地，**不得决定用哪个皮肤**；皮肤也不得假设“桌面 = Spotify、移动 = Expressive”。
   - 兼容性由 `AppSkin.supportedFormFactors` 与 `AppSkin.capabilities` 表达，由 `resolvedSkinProvider` 统一裁决。
3. **数据层收口**：页面不再 import `src/rust/api`；Repository 负责 API、缓存、错误映射；Provider 只编排状态。
4. **共享 UI 不依赖皮肤 token**：共享组件通过参数/`ThemeExtension` 取值，不 import `lib/design` 或 Spotify tokens。
5. **导航契约共享，导航实现各自**：路由名与参数共享；页面构建器由皮肤提供。
6. **渐进迁移**：每一步可编译、可回滚；不做“大爆炸式目录搬迁”。

### 11.2 目标目录

```
lib/
├── app/                      # 入口、bootstrap、全局维度
│   ├── app.dart
│   ├── bootstrap.dart
│   ├── app_mode.dart
│   ├── app_locale.dart
│   ├── app_form_factor.dart
│   └── skin/
│       ├── app_skin.dart          # 契约 v2
│       ├── app_skin_provider.dart # 用户选择 + 回退
│       └── app_skin_registry.dart
│
├── core/                     # 平台能力，无 Flutter UI 依赖
│   ├── playback/             # 后端接口 + mpv 实现 + 音频会话（不含 UI 状态）
│   ├── services/             # 窗口、目录、SAF
│   └── routing/              # 路由名、参数模型（无页面）
│
├── data/                     # 新增：数据访问
│   ├── api/                  # Rust API 适配（业务代码唯一 import src/rust 的地方）
│   ├── repositories/         # 在线、本地库、Subsonic、设置、搜索历史
│   └── models/               # DTO / 领域模型
│
├── features/                 # 新增：按功能组织的状态与共享 UI
│   ├── player/               # player_provider、队列、封面、歌词、audio handler 适配
│   ├── library/
│   ├── search/
│   ├── settings/
│   ├── online/
│   └── stats/
│
├── ui/                       # 新增：皮肤无关结构组件
│   ├── media/                # 卡片、行、封面容器（接受样式参数）
│   ├── layout/
│   └── feedback/
│
├── skins/
│   ├── expressive/
│   │   ├── expressive_skin.dart
│   │   ├── design/           # 从 lib/design 迁入
│   │   ├── pages/mobile/     # 从 pages/mobile 迁入（B 类）
│   │   ├── pages/desktop/    # 从 pages/desktop 迁入（C 类，决定去留）
│   │   └── shell/
│   └── spotify_desktop/
│       ├── spotify_desktop_skin.dart
│       ├── tokens/
│       ├── pages/
│       └── shell/
│
├── shared/                   # 触觉、insets、格式化等
├── l10n/
└── src/rust/                 # 生成代码，不手改
```

说明：

- `data` 与 `features` 是新增层；`design` 最终迁入 `skins/expressive/design`，避免“全局设计系统 = Expressive 特权”。
- `ui` 只放结构组件（布局、列表行、封面容器），不放颜色/圆角常量；Expressive/Spotify 各自注入 token。
- `pages/desktop` 与 `pages/mobile` 不保留在根目录，Phase 4 完成后消失。
- `LaetibeatAudioHandler` 与 `AudioFocusService` 需要读取播放状态，最终应落在 `features/player/`（或 core 定义状态接口、由 features 实现），不能继续让 `core` 反向 import `widgets`。

### 11.3 允许的依赖方向

```mermaid
flowchart TD
    App["app"] --> Skins["skins"]
    App --> Features["features"]
    Skins --> Features
    Skins --> UI["ui"]
    Skins --> Design["skin 自有 design/tokens"]
    Features --> Data["data"]
    Features --> UI
    Features --> Core["core"]
    Data --> Core
    UI --> Shared["shared"]
    Design --> Shared
    Core --> Shared
```

硬规则：

1. `core` 不得 import `features` / `skins` / `ui` / `data`。
2. `data` 不得 import `features` / `skins` / `ui`。
3. `ui` 不得 import `features` / `skins` / `data`。
4. `features` 不得 import `skins`。
5. `skins` 之间不得互相 import（共享能力下沉到 `features`/`ui`）。
6. 只有 `data/api` 可以 import `src/rust/api`；唯一例外是 `app/bootstrap.dart` 的初始化调用（建库、LX 存储、统计库），且不得承载业务查询。

### 11.4 `AppSkin` 契约 v2

```dart
enum SkinCapability {
  materialYouTheme,
  lightDarkMode,
  desktopWindowChrome,
  mobileBottomNavigation,
  onlineAccounts,
  localPlayback,
}

abstract class AppSkin {
  AppSkinId get id;

  /// 该皮肤可运行的设备形态；app 据此做兼容性回退。
  Set<AppFormFactor> get supportedFormFactors;

  /// 该皮肤支持的能力；设置页据此隐藏/禁用不适用项。
  Set<SkinCapability> get capabilities;

  Widget buildRoot(BuildContext context, WidgetRef ref);
}
```

配套：

- `appSkinProvider` 输出“用户偏好 + 当前形态可用皮肤列表 + 回退结果”，而不是裸 `AppSkinId`。
- `app.dart` 只 watch 解析后的 `ResolvedSkin`，不再做设备判断。
- 设置页新增“外观 → 皮肤”，仅展示 `supportedFormFactors` 包含当前形态的皮肤。
- 切换皮肤时保留 `ProviderScope`，只重建 `KeyedSubtree`；播放状态不丢（Provider 在 root 之上）。

### 11.5 导航契约

```dart
// core/routing/app_routes.dart —— 只有名字与参数，没有 Widget
abstract final class AppRoutes {
  static const home = '/';
  static const search = '/search';
  static const settings = '/settings';
  static const playback = '/playback';
  static const libraryDetail = '/library/detail';
}

// 每个皮肤提供构建器
typedef SkinPageBuilder = Widget Function(BuildContext, Object? arguments);

abstract class SkinRouter {
  Map<String, SkinPageBuilder> get pages;
  Route<dynamic>? onGenerateRoute(RouteSettings settings);
}
```

要求：

- 共享层只发 `Navigator.pushNamed(context, AppRoutes.search, arguments: ...)`。
- 皮肤决定某路由是否存在；不存在时统一回退到 `home` 并记录日志。
- root Navigator key 由 app 注入，不由皮肤各自创建。
- 旧桌面嵌套 Navigator 与 Spotify 自有 Navigator 在 Phase 3/4 收敛为“单 root + 皮肤内可选二级栈”。

### 11.6 主题契约

```dart
class SkinThemeInput {
  final AppThemeMode mode;
  final Color seed;
  final Color? artworkColor;
  final double intensity;
  final bool amoled;
  final double density;
}

abstract class SkinThemeBuilder {
  ThemeData build(SkinThemeInput input);
}
```

- Expressive：`MaterialYouThemeHost` 消费 `SkinThemeInput`，不再读播放器/设置 Provider。
- Spotify：忽略大部分输入（品牌固定），但至少尊重 `mode`（可选）与 `density`。
- 共享组件通过 `ThemeExtension<AppSemanticColors>` 取色，不直接 import 任一皮肤。

### 11.7 数据契约

```dart
abstract class OnlineRepository {
  Future<List<OnlineTrack>> search(String query, {int page});
  Future<OnlineTrackDetail> detail(String id);
  Future<void> favorite(String id, bool value);
}
```

- Provider 改为 `onlineRepositoryProvider` 的消费者。
- 页面只读 Provider，不 import `src/rust/api`。
- Mock 皮肤若要保留，必须实现同一 Repository 接口的 `MockOnlineRepository`，而不是另一套 `mock_data` 页面。

### 11.8 目标架构结论

- **皮肤数量可增长**：新增皮肤 = 新目录 + 实现契约 + 复用 `features/ui`。
- **模式 × 形态 × 皮肤正交**：组合由 `ResolvedSkin` + `AppMode` 决定，不再硬编码。
- **数据可测试**：Repository 可单测，Provider 可 override，UI 可用 fake。
- **迁移可渐进**：每一层都可以先用适配器包住旧代码（例如 `LegacyOnlineRepository` 内部仍调原 Provider），再逐步替换。

---

## 12. 差距分析

| 维度 | 当前 | 目标 | 差距 | 阻塞迁移 | 工作量 |
|---|---|---|---|---|---|
| 皮肤切换 | 入口硬编码，`ui.skin` 不读 | 用户可选 + 形态回退 | 契约缺能力声明、无设置入口 | 是（Phase 0/2） | 小 |
| 桌面可用性 | Mock 假播放 | 真实播放/搜索/收藏 | 真实壳未接线 | 是（Phase 3） | 中 |
| 页面归属 | 页面在 `pages/*`，皮肤只宿主 | 页面在 `skins/expressive` | 33k 行迁移 + 业务剥离 | 是（Phase 4） | 很大 |
| 数据层 | 无 Repository，83 文件直连 Rust | `data/` + Repository | 需新建层并改 162 Provider 的依赖 | 是（Phase 1） | 大 |
| Provider 位置 | widgets/pages 混放 | `features/*/application` | 需逐类搬迁 | 是（Phase 1/4） | 大 |
| core 依赖 | 反向依赖 widgets | core 只依赖 shared/core | 需上提接口 | 是（Phase 1） | 中 |
| design 依赖 | 反向依赖 widgets | 主题输入参数化 | 需改 `MaterialYouThemeHost` | 是（Phase 2） | 中 |
| 共享 UI | `library_browser` 等依赖 design | `ui/` 结构组件 | 需重写样式注入 | 否（Phase 4） | 中 |
| 导航 | 三套栈 | 路由名 + 皮肤构建器 | 需统一契约 | 是（Phase 2/4） | 大 |
| 主题 | 三套体系 | 语义 token + 皮肤 builder | 需抽 `SkinThemeInput` | 是（Phase 2） | 中 |
| 设置 | 每个皮肤一套 | 共享设置模型 + 皮肤表单 | 需拆设置 Provider | 是（Phase 1/3） | 大 |
| 测试 | 启动/导航冒烟 | 契约 + 边界 + 皮肤回归 | 需补 15+ 用例 | 否（贯穿） | 中 |
| 死代码 | 9+ 文件无引用 | 零未引用 | 清理 | 否（Phase 0/4） | 小 |
| 文档一致性 | 文档描述真实版，运行 Mock | 文档 = 代码 | 需更新 | 否 | 小 |

---

## 13. 分阶段迁移计划

> 总原则：**每阶段独立可编译、可测试、可回滚；不合并跨阶段的大 PR；先建契约，再搬代码。**
>
> 工作量评级：小（≤3 天）/ 中（1–2 周）/ 大（2–4 周）/ 很大（4–8 周），以 1 名熟悉项目的工程师估算。

### Phase 0 — 契约与护栏（小）

#### 目标

1. 把“多 Skin”从文档变成**可验证契约**，但不改变用户可见行为。
2. 建立依赖边界的自动检查，防止后续 PR 继续反向依赖。
3. 补齐皮肤选择的最小测试基线。

#### 具体任务

- `AppSkin` 增加 `supportedFormFactors`（Phase 0：Expressive 先只声明 mobile，Spotify 声明 desktop；Phase 4 验证旧桌面页后再给 Expressive 加 desktop）。
- `AppSkinRegistry` 增加 `skinsFor(formFactor)`。
- 新增 `resolvedSkinProvider`：
  - 读取 `appSkinProvider`；
  - 若为空 → 使用当前设备默认（desktop=Spotify，mobile=Expressive）；
  - 若皮肤不支持当前形态 → 回退默认并记录 warning。
- `app.dart` 改为 watch `resolvedSkinProvider`，删除硬编码三元表达式。
- 新增测试：
  - 空偏好 + desktop → Spotify；
  - 空偏好 + mobile → Expressive；
  - 偏好 Expressive + desktop → 回退 Spotify（Phase 4 打开 Expressive 桌面支持后改为断言 Expressive）；
  - 未知 id → Expressive。
- 新增 `test/layer_boundary_test.dart`：扫描 import，先只强制两条：
  - `core/**` 不得 import `widgets/**`、`pages/**`、`skins/**`；
  - `skins/a/**` 不得 import `skins/b/**`。
  - 初期可用 `skip` 标记已知违规，逐条 burn down。
- 记录基线：`flutter analyze`、`flutter test`、桌面/移动手工启动。

#### 影响文件

| 类型 | 文件 |
|---|---|
| 新增 | `test/skin_selection_test.dart`、`test/layer_boundary_test.dart`、`docs/architecture/`（本文档） |
| 修改 | `lib/app/app.dart`、`lib/app/skin/app_skin.dart`、`lib/app/skin/app_skin_registry.dart`、`lib/app/skin/app_skin_provider.dart`、`lib/skins/expressive/expressive_skin.dart`、`lib/skins/spotify_desktop/spotify_desktop_skin.dart` |
| 不变 | `lib/pages/**`、`lib/widgets/**`、`lib/design/**`、`lib/core/**`、`lib/src/rust/**` |

#### 前置条件

- 无。当前 `flutter analyze` 0 error/0 warning 是良好起点。

#### 风险

- 低。唯一行为变化是“持久化了 `ui.skin` 的用户”会走新解析；由于当前无设置入口，实际用户几乎不存在。
- 若曾手工改过 prefs，可能出现“桌面启动 Expressive”的旧桌面 UI；需在 Phase 0 明确：**Phase 4 前，桌面只允许 Spotify**，即 `ExpressiveSkin.supportedFormFactors` 暂时只写 mobile，Phase 4 再打开 desktop。这一条能彻底消除风险。

#### 编译验证

```bash
cd laetibeat_flutter
flutter analyze --no-fatal-infos
flutter test test/app_skin_test.dart test/skin_selection_test.dart test/desktop_navigation_test.dart
```

手工：移动端启动到首页；桌面启动到 Mock 壳；改 prefs 为未知值后仍能启动。

#### 回滚

- 单 commit revert 即可；不涉及数据迁移。

#### 工作量

**小**：1–3 天。

---

### Phase 1 — 数据层与依赖解耦（大）

#### 目标

1. 建立最小 `data/` 与 `features/`，让页面与皮肤不再直接依赖 Rust API。
2. 切断 `core → widgets`、`design → widgets` 两条反向依赖。
3. 把“定义在 UI/页面里的 Provider”迁到 `features`。
4. 消除搜索历史键、图片代理、主题输入等重复/错位逻辑。

#### 具体任务（按依赖顺序）

1. **上提播放接口**
   - `widgets/player/playback_backend.dart` → `core/playback/playback_backend.dart`；
   - 更新 `core/providers/playback_backend_provider.dart`、`core/playback/*`、`bootstrap`、相关测试；
   - `core` 不再 import `widgets`。
2. **上提持久化**
   - `widgets/settings/persistence.dart` → `data/settings/app_preferences.dart`（或 `features/settings/data`）；
   - `app/app_mode.dart`、`app/app_locale.dart` 改为依赖新位置；
   - 统一 `kAppSkinKey`、主题键、搜索键的命名空间。
3. **抽主题输入**
   - `MaterialYouThemeHost` 不再 import `cover_provider` / `appearance_color_settings`；
   - 新增 `SkinThemeInput`（mode、seed、artworkColor、intensity、amoled、density），由 `ExpressiveSkin` 组装后传入；
   - 主题设置 Provider 从 `appearance_color_settings.dart` 等 UI 文件迁到 `features/settings/theme/`。
4. **抽图片代理**
   - `widgets/online_cover.dart` 中的 proxy URL / headers Provider → `data/network/image_proxy.dart`；
   - `spotify_cover.dart` 改依赖新位置，删除跨皮肤 import。
5. **建 Repository（适配器模式，不重写业务）**
   - `OnlineRepository`：先包住现有 `online_provider` / Rust 调用，接口稳定后再替换内部；
   - `LibraryRepository`：包住 `music_library_provider` + 本地 Rust API；
   - `SearchHistoryRepository`：统一键规则，替换 3 处实现；
   - `SettingsRepository`：统一 prefs 读写；
   - `LyricsRepository`：保留并提升为正式接口。
6. **迁页面内 Provider**
   - `library_source_filter.dart` → `features/library/application/`；
   - `detailCoverColorProvider` → `features/library/application/`；
   - `local_listen_footprint_provider.dart` → `features/stats/application/`；
   - `online_home_content.dart` 私有 FM Provider → `features/online/application/`；
   - `desktop_shell_controller.dart` 的导航 Provider → `features/navigation/` 或 Expressive 皮肤内（Phase 4 决定）。
7. **解 `playback_panel → pages/mobile`**
   - 用回调/路由接口替代直接 import：`onOpenLyrics`、`onOpenQueue`、`onOpenSettings`；
   - 移动端注入具体页面构建器；桌面/Spotify 传空实现或自有页面。
8. **禁止新增违规**
   - `layer_boundary_test` 从 `skip` 改为失败；
   - 增加规则：`data` 不得 import `features/skins/ui`；`features` 不得 import `skins`。

#### 影响文件

| 类型 | 范围 |
|---|---|
| 新增 | `lib/data/**`、`lib/features/**`、`lib/core/routing/**`；强化 Phase 0 的 `test/layer_boundary_test.dart` |
| 修改 | `lib/core/playback/**`、`lib/core/providers/**`、`lib/app/{app_mode,app_locale}.dart`、`lib/design/theme/material_you_theme_host.dart`、`lib/widgets/player/{player_provider,cover_provider,cover_color,playback_panel,lx_search_provider}.dart`、`lib/widgets/settings/{persistence,online_provider,mode_host,appearance_color_settings}.dart`、`lib/widgets/online_cover.dart`、`lib/pages/mobile/{library,stats,home}/**` 中定义 Provider 的文件、`lib/app/bootstrap.dart` |
| 不变 | 绝大多数页面 UI、`lib/src/rust/**`、`l10n`、Spotify 的 Mock 壳 |

预估：新增 15–25 文件，修改 50–70 文件。

#### 前置条件

- Phase 0 完成；`layer_boundary_test` 可运行。
- 明确“Repository 先适配、后替换”的策略，避免一次性重写 162 个 Provider。

#### 风险

- **播放回归**：`player_provider` 依赖链最长；必须先用测试覆盖播放/暂停/切歌/队列。
- **主题色变化**：`SkinThemeInput` 组装错误会导致封面取色/AMOLED 异常；需要截图对比。
- **DI 顺序**：`bootstrap` 的 override 若漏改，会在启动时报 `UnimplementedError`。
- **迁移期双入口**：旧 Provider 与新 Repository 并存，需明确“只允许新代码走 Repository”，旧代码逐步替换。

#### 编译验证

```bash
flutter analyze --no-fatal-infos
flutter test
# 重点
flutter test test/player_queue_edit_test.dart test/player_fade_behavior_test.dart test/playback_cover_provider_test.dart test/mobile_shell_navigation_test.dart test/design_system_smoke_test.dart
```

手工矩阵：4 种模式 × 播放/暂停/切歌/队列/歌词/主题切换/封面取色。

#### 回滚

- Repository 全部以“适配器”形式接入，保留旧 Provider 路径；
- 每个 PR 独立可 revert；
- `bootstrap` 增加 `useLegacyDataLayer` 开关（默认 false），出问题时一行切回。

#### 工作量

**大**：3–5 周。

---

### Phase 2 — Skin 调度、主题与导航契约（中）

#### 目标

1. 用户可以在设置中选择皮肤；不支持的组合自动回退。
2. 皮肤能力可被设置页读取，隐藏不适用项。
3. 主题与路由从“皮肤各自实现”升级为“共享契约 + 皮肤实现”。

#### 具体任务

1. `AppSkin` v2：`supportedFormFactors`、`capabilities`。
2. `resolvedSkinProvider`：
   - 输入：`appFormFactorProvider`、`appSkinProvider`、registry；
   - 输出：`ResolvedSkin { skin, requested, fallbackReason }`；
   - `app.dart` 只消费结果。
3. 设置入口：
   - 移动：`mobile_appearance_settings_page.dart` 增加“皮肤”项；
   - 桌面：`settings/appearance_settings.dart` 或 Spotify 设置页增加入口；
   - 仅列出 `supportedFormFactors.contains(current)` 的皮肤。
4. 切换体验：
   - `KeyedSubtree` 保留；
   - 切换时保持 `ProviderScope`，播放状态不丢；
   - 若目标皮肤不支持当前模式（例如 Spotify 不支持 QQ），提示并回退模式或禁用选项。
5. 主题契约：
   - `SkinThemeInput` + `SkinThemeBuilder`；
   - Expressive 用 `MaterialYouThemeHost` 实现；
   - Spotify 用固定主题实现，但至少尊重 `density`，并在设置页说明“品牌主题固定”。
6. 路由契约：
   - 新增 `core/routing/app_routes.dart`（只有常量/参数模型）；
   - Expressive 的 `mobileOnGenerateRoute` 改为读常量；
   - Spotify 的新页面逐步改用命名路由；
   - root Navigator key 由 app 注入（构造函数或 `AppNavigationScope`），皮肤不再各自创建主 key。
7. 测试：
   - 切换后重启仍保持；
   - unsupported 组合回退；
   - 皮肤切换后播放不中断；
   - 路由名在两端都存在或明确回退。

#### 影响文件

| 类型 | 文件 |
|---|---|
| 新增 | `lib/app/skin/resolved_skin.dart`、`lib/core/routing/app_routes.dart`、`lib/core/routing/skin_router.dart`、`lib/design/theme/skin_theme_input.dart`、`test/skin_switch_test.dart` |
| 修改 | `app/skin/*`、`app/app.dart`、`skins/expressive/expressive_skin.dart`、`skins/spotify_desktop/spotify_desktop_skin.dart`、`pages/mobile/settings/appearance/mobile_appearance_settings_page.dart`、`widgets/settings/appearance_settings.dart`、`skins/spotify_desktop/pages/spotify_settings_page.dart`、`design/theme/material_you_theme_host.dart`、`pages/mobile/routes.dart` |
| 不变 | 页面主体、数据 Provider、Rust 层 |

#### 前置条件

- Phase 0 完成；
- Phase 1 的主题输入上提完成（至少 `SkinThemeInput` 可用）。

#### 风险

- **桌面 Expressive 暴露**：若 Phase 4 未完成，旧桌面页可能 bit rot。Phase 2 默认只允许“移动 Expressive / 桌面 Spotify”，把 Expressive 桌面作为隐藏实验项。
- **状态丢失**：切换皮肤重建整棵树；需确认播放 Provider 在 root 之上，且队列不丢。
- **设置项分裂**：两个皮肤各有一套设置页，皮肤选择入口要放在“共享设置模型”里，而不是各写一遍。

#### 编译验证

```bash
flutter analyze --no-fatal-infos
flutter test test/skin_switch_test.dart test/app_skin_test.dart test/mobile_shell_navigation_test.dart
```

手工/测试：当前真实皮肤各形态只有 1 个，因此用测试注入 fake skin 验证切换链路；真实环境验证“偏好被持久化 + 重启后解析一致 + 不支持组合回退提示”。

#### 回滚

- 增加 `kSkinSelectionEnabled`（默认 false）；
- 关闭后回到 Phase 0 的“平台默认”行为；
- 设置入口隐藏，不影响已持久化值。

#### 工作量

**中**：1–2 周。

---

### Phase 3 — 桌面皮肤收敛（大）

#### 目标

1. 结束“真实代码死、Mock 代码活”的状态。
2. 桌面端具备真实播放、搜索、收藏、设置能力。
3. Mock 只作为测试/演示资产，不进入正式运行路径。

#### 决策门（Phase 3 开始前必须拍板）

| 方案 | 内容 | 适用条件 | 代价 |
|---|---|---|---|
| **3A（推荐）** | 接通 `SpotifyShell` 为正式桌面 UI，删除或隔离 Mock | 目标是“桌面可用” | 2–4 周，需补桌面测试 |
| 3B | 保留 Mock 但明确标记 Demo，正式桌面暂不可用 | 仅做架构演示 | 产品缺口，文档必须改口 |
| 3C | 桌面改用 Expressive 旧桌面壳，放弃 Spotify | 想减少一套 UI | 旧桌面壳 5.6k 行需修复，且与移动不一致 |

> 推荐 3A：真实页面已经写完（1,569 + 2.4k 行），沉没成本最高，收益最直接。

#### 具体任务（3A）

1. **接线**
   - `SpotifyDesktopSkin.buildRoot` 的 `home` 改为 `const SpotifyShell()`；
   - 删除 `mock_shell.dart` 的 import；
   - 确认 `SpotifyShell` 的 Navigator、窗口控制、侧栏在真实 `MaterialApp` 下工作。
2. **真实播放**
   - 队列、播放/暂停、进度、音量、上下曲全部走 `playerProvider`；
   - 删除 Mock 计时器；
   - 验证桌面音频后端（mpv）与窗口服务。
3. **真实数据**
   - 首页/搜索/收藏/歌单/设置页改走 Phase 1 的 Repository/Provider；
   - 删除 `mock_data.dart` 的运行时依赖；
   - 图片封面走 `image_proxy`，不再 import `online_cover`。
4. **业务去重**
   - 登录：用共享登录流程/Repository，移除硬编码 `source: 'netease'`；
   - 模式切换：调用 `ModeHostController`，删除 `_switchMode` 私有实现；
   - 搜索历史：用 `SearchHistoryRepository`，删除硬编码键；
   - 模式文案：用 `AppMode` 统一文案。
5. **主题**
   - 至少尊重 `AppThemeMode`（light/dark）与 `density`；
   - 若坚持品牌固定色，在设置页明确“Spotify 皮肤使用固定深色主题”，并把该能力写入 `capabilities`。
6. **Mock 处置**
   - 方案 A：移动到 `lib/skins/spotify_desktop/experimental/` 并加 `@visibleForTesting`；
   - 方案 B：删除 `mock/`，用 `MockOnlineRepository` + 真实页面做测试；
   - 二选一，不允许正式入口引用。
7. **测试**
   - `test/spotify_desktop_shell_test.dart`：用 Provider override 渲染壳，断言侧栏/首页/搜索入口；
   - 播放交互测试：点播放 → `playerProvider` 状态变化；
   - 登录流程测试：fake repository；
   - 窗口控制仅做 smoke（平台相关）。
8. **拆分**
   - `spotify_shell.dart` 1,569 行拆为 `top_bar`、`sidebar`、`main_panel`、`window_controls`、`now_playing`；
   - 为 Phase 4 的目录迁移减负。

#### 影响文件

| 类型 | 文件 |
|---|---|
| 新增 | `test/spotify_desktop_shell_test.dart`、`test/spotify_playback_test.dart`、可选 `experimental/mock_*` |
| 修改 | `skins/spotify_desktop/spotify_desktop_skin.dart`、`shell/spotify_shell.dart`、`pages/spotify_{home_view,search_page,settings_page,collection_page,fullscreen_page,login_page,local_home_view,subsonic_home_view,top_list_page}.dart`、`widgets/spotify_{cover,media,track_row}.dart`、`data/**` 相关 Repository |
| 删除/隔离 | `mock/mock_shell.dart`、`mock/mock_pages.dart`、`mock/mock_widgets.dart`、`mock/mock_data.dart` |
| 不变 | 移动端 Expressive 页面、Rust 层、l10n |

#### 前置条件

- Phase 1 至少完成：播放、在线、设置、搜索历史四条 Repository/Provider 迁移；
- Phase 2 的皮肤选择可用（用于灰度/回滚）；
- 桌面平台（Linux/Windows/macOS）至少一个可手工验证。

#### 风险

- **真实桌面从未运行**：可能存在大量隐藏问题（焦点、快捷键、窗口缩放、滚动）。
- **认证/网络**：桌面登录、Cookie、代理与移动端不同。
- **共享 Provider 回归**：修 Spotify 时可能影响移动端。
- **范围蔓延**：Spotify 页面视觉细节容易失控；本阶段只保证“真实可用”，不追求像素级复刻。
- **Mock 删除后测试空缺**：需先补真实壳测试。

#### 编译验证

```bash
flutter analyze --no-fatal-infos
flutter test
flutter build linux --debug   # 或 windows/macos
```

手工清单：启动 → 登录 → 首页 → 搜索 → 播放 → 暂停 → 下一首 → 队列 → 收藏 → 设置 → 切模式 → 窗口最小化/最大化/关闭。

#### 回滚

- 保留 `useMockDesktopShell` 编译期常量（默认 false）；
- 出问题时一行切回 Mock，保证可发布；
- Mock 文件保留一个 release 周期后再删除。

#### 工作量

**大**：2–4 周。

---

### Phase 4 — Expressive 皮肤收拢与清理（很大）

#### 目标

1. `skins/expressive` 成为真正的皮肤：拥有 design、pages、shell。
2. 根目录不再有 `pages/mobile`、`pages/desktop`、`design`。
3. 共享 UI 下沉到 `lib/ui`，不依赖任一皮肤 token。
4. 删除死代码，更新文档与测试路径。

#### 具体任务（分批，每批独立 PR）

1. **建 `lib/ui` 并迁移共享结构组件**
   - `album_card`、`library_browser`、`remote_library_view` 的“结构”部分；
   - 样式通过 `AppSemanticColors` / 参数注入；
   - 保留旧文件作为 re-export shim，逐步切调用方。
2. **迁移 `lib/design` → `skins/expressive/design`**
   - 机械移动 + import 重写；
   - `lib/design/design.dart` 先保留 re-export；
   - 确认 `material_3_expressive` 依赖仍可解析。
3. **迁移移动页面（B 类）**
   - 批次 1：`player/`（先解 `mini_player_content` 跨壳复用）；
   - 批次 2：`home/`；
   - 批次 3：`search/`；
   - 批次 4：`library/`（最大，先拆 `online_detail_pages`）；
   - 批次 5：`settings/`；
   - 批次 6：`stats/` + 通用 widgets；
   - 每批：移动文件 → 重写 import → analyze → 测试 → 手工。
4. **处理桌面 C 类页面**
   - 若 Phase 3 决定保留 Expressive 桌面：迁入 `skins/expressive/pages/desktop`，修复 bit rot，补测试；
   - 若决定放弃：删除 `pages/desktop/**`（保留 `two_pane_layout`、`desktop_resize_handle` 到 `ui/`），同步删除 `DesktopDestination`、`DesktopApp` 分支。
5. **清死代码**
   - `widgets/player/squish_button_pair.dart`
   - `widgets/selectable_card_list.dart`
   - `widgets/settings/{audio_output,library,notifications,playback}_settings.dart`
   - `app/theme/app_theme.dart`
   - `pages/desktop/{chart_page,playlist_page,desktop_playback_page,device_panel,desktop_search_page}.dart`
   - 设计系统未用组件：先标记 `@Deprecated` 一个版本，再删除。
6. **拆 God Object（可与 3 并行）**
   - `online_detail_pages.dart` 按“用户/歌手/歌曲/歌单/评论”拆；
   - `online_home_content.dart` 拆出区块与 Provider；
   - `mobile_search_page.dart` 拆出历史、结果、筛选、建议；
   - `player_provider.dart` 拆出队列、播放控制、统计、错误；
   - `online_provider.dart` 按领域拆为多个文件。
7. **收尾**
   - 删除根目录空壳与 shim；
   - 更新 README/架构文档/目录说明；
   - 更新测试 import 与 golden 路径；
   - 在 CI 中加入 `layer_boundary_test` 和“根目录不得出现 pages/design”检查。

#### 影响文件

| 类型 | 范围 |
|---|---|
| 移动 | 约 77 个移动页面 + 33 个 design 文件 |
| 移动/删除 | 35 个桌面页面（保留或删除由决策门决定） |
| 修改 import | 约 40–60 个文件（widgets、skins、tests） |
| 删除 | 9 个死代码文件 + 未用设计组件（延后一个版本） |
| 新增 | `lib/ui/**`、`skins/expressive/design/**`、`skins/expressive/pages/**`、`skins/expressive/shell/**`、迁移 shim |
| 不变 | `lib/src/rust/**`、`lib/l10n/**`、`skins/spotify_desktop/**`、`core` 的播放接口 |

#### 前置条件

- Phase 1 完成（业务已剥离，页面可安全移动）；
- Phase 2 完成（路由契约可重写 import）；
- Phase 3 决策门已拍板（桌面 C 类去留）；
- 团队约定“迁移 PR 不改行为”，行为修复单独 PR。

#### 风险

- **超大 diff 与合并冲突**：必须分批、短周期合并；冻结同期大功能。
- **隐藏耦合**：页面之间、页面与 widgets 之间的 import 可能在移动时才暴露；用 `analyze` + 全量测试兜底。
- **测试路径失效**：大量测试 import `package:laetibeat/pages/...`；需同步改。
- **设计系统语义变化**：`ui/` 组件参数化后，视觉可能漂移；需要截图/黄金测试。
- **桌面 Expressive 复活成本**：若选择保留，5.6k 行旧代码可能已 bit rot；若删除，需确认无用户依赖。

#### 编译验证

```bash
flutter analyze --no-fatal-infos
flutter test
flutter build linux --debug
flutter build apk --debug        # 或对应移动目标
```

手工矩阵：

- 移动 × 4 模式 × Expressive：首页/搜索/库/播放/设置；
- 桌面 × 4 模式 × Spotify：登录/搜索/播放/队列/设置；
- 若保留 Expressive 桌面：桌面 × Expressive 同上；
- 皮肤切换 + 重启 + 播放不中断。

#### 回滚

- 每个批次独立 commit/PR；
- 目录迁移使用 `git mv`，保留 re-export shim 一个版本；
- 出问题时 revert 单批，不影响其他批次；
- 不删除旧文件直到新路径稳定一个 release。

#### 工作量

**很大**：4–8 周（不含 Phase 3 的桌面修复）。

---

## 14. 工作量汇总

| 阶段 | 评级 | 单人估算 | 2–3 人并行 | 主要不确定性 |
|---|---|---|---|---|
| Phase 0 契约与护栏 | 小 | 1–3 天 | 1 天 | 极低 |
| Phase 1 数据层与解耦 | 大 | 3–5 周 | 2–3 周 | Repository 边界划分、播放回归 |
| Phase 2 皮肤调度/主题/导航 | 中 | 1–2 周 | 1 周 | 状态保持、桌面 Expressive 暴露 |
| Phase 3 桌面皮肤收敛 | 大 | 2–4 周 | 1.5–2.5 周 | 真实桌面从未跑通、认证/窗口 |
| Phase 4 Expressive 收拢 | 很大 | 4–8 周 | 3–5 周 | 超大 diff、隐藏耦合、测试路径 |
| **合计** | **很大** | **11–20 周** | **8–13 周** |  |

### 14.1 最小可行路径（如果资源有限）

如果目标只是“**桌面真正可用 + 皮肤可切换**”，可以只做：

```
Phase 0（1–3 天）
  → Phase 1 的最小集：播放 / 在线 / 设置 / 搜索历史 四条 Repository（1.5–2.5 周）
  → Phase 2（1 周）
  → Phase 3（2–3 周）
```

约 **5–7 周**，即可得到：

- 用户可切换皮肤（移动 Expressive / 桌面 Spotify）；
- 桌面真实播放与搜索；
- 数据访问收口到 Repository（至少核心链路）。

Phase 4（页面搬迁）可以后置；它主要解决“目录纯度”，不解决“能不能用”。但如果不做 Phase 4，`skins/expressive` 会长期名不副实，新增皮肤仍会复制页面。

### 14.2 不建议的路径

- **先搬 3 万行页面**：会把业务逻辑、Provider、跨壳复用一起搬进 `skins/expressive`，之后更难拆。
- **先删 Mock**：没有真实桌面替代前删除，会让桌面直接不可用。
- **先重写 `player_provider`**：它是所有链路的汇合点，先重写会把数据层迁移和播放重构混在一起，风险不可控。

---

## 15. 风险清单

| 风险 | 概率 | 影响 | 触发点 | 缓解 |
|---|---|---|---|---|
| 桌面真实壳无法在短期跑通 | 中 | Phase 3 延期/回退 Mock | 首次接线 | 先做 1 天 spike，验证登录/播放/窗口；不通过则转 3B |
| 播放回归 | 中 | 高 | Phase 1 上提接口 | 先补播放测试；适配器双路径；灰度 |
| 主题色/封面取色回归 | 中 | 中 | Phase 1/2 抽 `SkinThemeInput` | 截图对比；保留旧路径开关 |
| 皮肤切换丢播放状态 | 中 | 中 | Phase 2 | 播放 Provider 置于 root；切换测试 |
| 超大迁移 PR 冲突 | 高 | 中 | Phase 4 | 分批、短周期、冻结功能、`git mv` |
| 测试路径大面积失效 | 高 | 低-中 | Phase 4 | 先批量替换 import；CI 全量跑 |
| 桌面 Expressive 旧代码 bit rot | 高 | 中 | 决定保留时 | 先 smoke；修不动就删除 |
| Spotify 认证/网络差异 | 中 | 高 | Phase 3 | 复用 Repository；桌面专项测试 |
| 共享 Provider 改动影响移动 | 中 | 高 | Phase 3 | 移动回归清单；PR 分离 |
| Mock 删除后无测试替身 | 中 | 中 | Phase 3 | 先建 `MockOnlineRepository` + 真页测试 |
| 团队对“皮肤”定义不一致 | 中 | 中 | 全程 | 以本文档 11.1 原则为准；评审 checklist |
| 文档再次落后于代码 | 高 | 低 | 全程 | 每阶段结束更新本文档“现状”章节 |

### 15.1 风险优先级

1. **桌面真实化**（产品可用性）> 2. **播放/主题回归**（核心体验）> 3. **迁移冲突**（交付节奏）> 4. **目录纯度**（长期维护）。

---

## 16. 不要动清单（Do Not Touch）

以下内容在当前阶段**不应**成为重构对象；它们是高风险或与目标无关：

1. **`lib/src/rust/**` 生成代码**：不手改；接口变更走 flutter_rust_bridge 生成流程。
2. **`lib/l10n/generated/**`**：不手改；改 arb 后重新生成。
3. **播放引擎内部**：`mpv_audio_backend.dart`、`laetibeat_audio_handler.dart` 的播放逻辑；Phase 1 只移动接口/依赖，不改行为。
4. **`player_provider` 的播放状态机**：Phase 1 只做依赖注入与拆分准备，不重写队列/切歌/错误处理。
5. **Rust API 契约与数据模型**：不在 UI 架构迁移中改协议。
6. **`pubspec.yaml` 的 `material_3_expressive` / `material_ui` 版本**：迁移期间不升级大版本，避免 UI 行为漂移。
7. **`docs/` 下其他既有文档**：除新增本文档外，不改写历史决策记录；需要更新时单独标注。
8. **用户数据与 prefs 键**：`ui.skin`、主题键、搜索历史键的**值**不要改；只统一读写入口。改键必须做迁移。
9. **桌面窗口服务**：`window_service.dart` 的平台实现；Phase 3 只调用，不重写。
10. **未确认归属的用户改动**：工作区中 `pubspec.lock` 与未跟踪文档不要顺手提交/删除。

### 16.1 可以动但必须小步

- `AppSkin` 契约：只增字段，不删旧方法；
- `MaterialYouThemeHost`：先加参数、后删 Provider 读取；
- `playback_panel`：先用回调替换 import，再考虑拆分；
- `pages/desktop`：先标记，不删除，等 Phase 3 决策。

---

## 17. 验收标准

### 17.1 全局验收（架构目标达成）

1. **皮肤可切换**
   - 设置页可选择当前形态支持的皮肤；
   - 重启后保持；
   - 不支持组合自动回退并有提示；
   - 切换后播放不中断。
2. **皮肤边界**
   - `skins/a` 不 import `skins/b`；
   - `skins` 不 import `pages/mobile` / `pages/desktop`（迁移完成后根目录不再存在这两个目录）；
   - `features` 不 import `skins`。
3. **数据边界**
   - 只有 `data/api` import `src/rust/api`；
   - 页面不直接读写 `SharedPreferences`；
   - 页面不直接调用 Rust API；
   - 搜索历史、模式切换、登录各只有一处实现。
4. **依赖方向**
   - `core` 不 import `widgets` / `pages` / `skins` / `design`；
   - `design`（或皮肤内 design）不 import `widgets`；
   - `ui` 不 import `features` / `skins` / `data`。
5. **桌面可用**
   - 正式桌面入口不是 Mock；
   - 真实播放、搜索、收藏、设置、队列可用；
   - 有桌面壳 smoke 测试。
6. **可编译**
   - `flutter analyze` 0 error/0 warning；
   - `flutter test` 全绿；
   - 至少一个桌面目标与一个移动目标 `build --debug` 成功。
7. **文档**
   - 本文档“现状”章节与代码一致；
   - `docs/ui-skins.md`、`docs/spotify-desktop-skin.md` 更新为实际行为；
   - 目录说明/README 更新。

### 17.2 分阶段验收

| 阶段 | 必须通过 |
|---|---|
| Phase 0 | 皮肤解析测试 4 条；边界测试可运行；analyze/test 绿；行为与基线一致 |
| Phase 1 | core/design 无反向依赖；4 条 Repository 可用；页面不再新增 Rust import；播放/主题手工矩阵通过 |
| Phase 2 | 皮肤选择/回退/保持/播放不中断；设置页只展示支持项；路由契约测试通过 |
| Phase 3 | 正式桌面为真实壳；Mock 不在发布路径；桌面 smoke + 播放测试；移动回归通过 |
| Phase 4 | 根目录无 `pages/`、`design/`；`lib/ui` 无皮肤依赖；死代码清零；全量测试 + 双端构建通过 |

### 17.3 反验收（出现即失败）

- 为了“先跑起来”在 `app.dart` 再加一层硬编码；
- 新皮肤直接 import `pages/mobile`；
- 页面里新增 `SharedPreferences` 读写；
- 把 Mock 数据接入真实 Provider 冒充真实功能；
- 用 `// ignore` 绕过边界测试；
- 在 Phase 4 的迁移 PR 里顺手改播放行为。

---

## 附录 A：关键代码位置索引

| 主题 | 文件 |
|---|---|
| 入口 | `lib/main.dart`、`lib/app/bootstrap.dart`、`lib/app/app.dart` |
| 皮肤契约 | `lib/app/skin/app_skin.dart`、`app_skin_registry.dart`、`app_skin_provider.dart` |
| Expressive 宿主 | `lib/skins/expressive/expressive_skin.dart` |
| Spotify 宿主 | `lib/skins/spotify_desktop/spotify_desktop_skin.dart` |
| Spotify 真实壳 | `lib/skins/spotify_desktop/shell/spotify_shell.dart` |
| Spotify Mock | `lib/skins/spotify_desktop/mock/mock_shell.dart` |
| 旧桌面壳 | `lib/pages/desktop/desktop_app.dart`、`shell/desktop_content.dart` |
| 移动壳 | `lib/pages/mobile/mobile_app.dart`、`mobile_navigation.dart` |
| 主题宿主 | `lib/design/theme/material_you_theme_host.dart` |
| 播放核心 | `lib/widgets/player/player_provider.dart`、`lib/core/playback/*` |
| 在线数据 | `lib/widgets/settings/online_provider.dart` |
| 设置持久化 | `lib/widgets/settings/persistence.dart` |

## 附录 B：审查中执行的验证

| 验证 | 结果 |
|---|---|
| `flutter analyze --no-fatal-infos` | 0 error / 0 warning；若干 info（弃用 API、`use_null_aware_elements` 等） |
| `flutter test test/app_skin_test.dart test/desktop_navigation_test.dart` | 全部通过 |
| 页面/Widget/Provider 反向引用扫描 | 见第 3、4、9 节 |
| 目录 import 矩阵 | 见第 2、9 节 |
| 死代码符号引用 | 12 个文件无生产引用，另有 3 个设计组件闲置（详见 P12） |
| 皮肤入口调用链 | `app.dart` 硬编码；`appSkinProvider` 生产零引用 |
| 测试覆盖 | 无 Spotify 桌面壳测试；无皮肤切换测试；无依赖边界测试 |

## 附录 C：术语

| 术语 | 含义 |
|---|---|
| Skin（皮肤） | 一套完整的表现层：`MaterialApp`、主题、导航壳、页面、交互；不包含业务数据逻辑 |
| Form Factor（形态） | mobile / desktop；由平台与尺寸决定 |
| AppMode（模式） | local / subsonic / netease / qq；决定数据来源与部分导航 |
| Presentation | 皮肤层；可替换 |
| Feature | 业务功能模块；跨皮肤共享 |
| Repository | 数据访问抽象；屏蔽 Rust API、缓存、错误 |
| Semantic Token | 语义化样式变量（如 `surface`、`onSurface`），由皮肤提供具体值 |

---

## 18. 最终优先级清单

### 18.1 必须现在做（Must Do Now）

1. **给 `AppSkin` 增加能力声明并接入 `resolvedSkinProvider`**（Phase 0）。
   - 这是所有后续工作的前提；不接调度，多 Skin 永远无法验收。
2. **建立依赖边界测试**（Phase 0）。
   - 先冻结 `core → widgets`、`skins 互引` 两条红线，防止债务继续增长。
3. **补皮肤选择与桌面入口测试**（Phase 0/2）。
   - 没有测试的“可切换”等于没有。
4. **明确桌面策略并停止“Mock 当正式”**（Phase 3 决策门）。
   - 这是产品问题，不是纯架构问题；越晚处理，真实桌面代码越难救。
5. **上提播放接口与持久化，切断 `core/design → widgets`**（Phase 1 最小集）。
   - 这是唯一能让“共享层”真正共享的改动。

### 18.2 可以以后做（Can Do Later）

1. `lib/design` → `skins/expressive/design` 的目录搬迁（Phase 4）。
2. 77 个移动页面迁入 `skins/expressive/pages`（Phase 4）。
3. 旧桌面 `pages/desktop` 的去留与迁移（Phase 4，依赖 Phase 3 决策）。
4. `lib/ui` 共享结构组件的完整抽取（Phase 4）。
5. God Object 的彻底拆分（`player_provider`、`online_provider`、`online_detail_pages`）。
6. 未使用设计系统组件的删除（先 `@Deprecated` 一个版本）。
7. 文档中历史设计意图的全面重写。

### 18.3 永远不要做（Never Do）

1. **不要在 `app.dart` 用设备形态硬编码皮肤**，也不要用“if desktop”散落在业务代码里。
2. **不要让皮肤互相 import**；共享能力下沉，不共享页面。
3. **不要让页面直接 import `src/rust/api`** 或直接读写 `SharedPreferences`。
4. **不要把 Mock 数据接入真实 Provider 冒充功能**；Mock 只能作为测试/演示替身。
5. **不要在未补测试前删除/重写 `player_provider` 的播放状态机**。
6. **不要为了迁移方便复制整页业务逻辑**；复制页面 = 复制债务。
7. **不要用 `// ignore` / 关闭 analyzer 来通过边界检查**。
8. **不要手改 `src/rust` 与 `l10n/generated`**。
9. **不要在大迁移 PR 中混入行为变更**；迁移与修复必须分离。
10. **不要把“皮肤”做成“主题换色”**；皮肤是页面、导航、交互、主题的完整表现层包。

---

> 本文档为只读审查产物。所有“迁移任务”均为后续建议，未在本次任务中修改任何代码。
