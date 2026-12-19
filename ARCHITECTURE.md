# Laetibeat Architecture

> 最后更新：2026-12-19
> 当前版本：`main` @ `v1.5.3`；`refactor/pages-features-layout` 已通过 PR #8 合入 `main`，`feature/equalizer-10-band-presets` 已通过 PR #9 合入 `main`，当前在 `main` 上继续完成播放页视觉、暗色模式、MiniPlayer 交互与在线/洛雪音质统一。下载功能已完成接口与存储方案评估，暂时不做。共享核心迁移评估后暂缓：当前只做 Flutter，不引入未使用的 Rust SDK 层；原型保留在 `feature/shared-core` 分支。`native` 已通过 PR #1 合入 `main`；`gomusic` 保留 go-music-api 实现（v1.0.2 时代），仅作回退。

## 0. 分支状态

```text
main                  稳定线；v1.1.0 起在线音源为两个 Rust sidecar
feature/equalizer-10-band-presets  10 段 EQ/MSEB/响度/声场/低音/动态音效、无缝播放、afade 淡入淡出与网络/LX 容错（已通过 PR #9 合入 main，保留）
feature/shared-core   共享核心原型，评估后暂缓，未合入
native                已合并 PR #1，保留历史
gomusic               go-music-api 回退线，冻结
api                   旧网易云 Node API 历史，冻结
mode-navigation / ui-skin-architecture / feature 分支  已合并并保留
feature/mpv-audio-kit  全平台播放引擎迁移到 mpv_audio_kit（进行中，未合入）
```

最近发布：`v1.0.0`（2026-11-26）至 `v1.5.3`（2026-12-11）。

模式：

| 模式 | 后端 | 形态 |
|---|---|---|
| 本地 | 现有本地库 | 进程内 Rust |
| Subsonic | `laetibeat_remote` | 进程内 Rust |
| QQ 音乐 | `laetibeat_qq_host` + `QQMusicApi-rs` | Rust sidecar |
| 网易云音乐 | `laetibeat_netease_host` + `ncm-api-rs` | Rust sidecar |

- 切换模式时先暂停播放，再停止当前 sidecar；不删除数据目录。
- Cookie / Credential 按模式保存在 `modes/{qq,netease}/`。
- 不依赖 Docker / NAS / Node / Python。
- 仅 Android / Linux 支持内置 sidecar；iOS 尚未接入。

## 1. 总览

```text
Flutter UI
  ├─ 本地音乐 / 播放器 / 设置 / 统计
  ├─ OpenSubsonic 客户端
  ├─ LX 音源（QuickJS）
  └─ 在线音源（QQ / 网易云）
        │ Riverpod providers
        ▼
Rust workspace
  ├─ laetibeat_core       本地音乐库、元数据、播放
  ├─ laetibeat_remote     OpenSubsonic
  ├─ laetibeat_lx         LX 运行时与解析
  └─ laetibeat_online     两个 online host 的统一 HTTP/DTO 客户端
        │ loopback HTTP + Bearer
        ▼
laetibeat_qq_host (GPL-3.0-only)     laetibeat_netease_host (MIT)
  └─ QQMusicApi-rs                     └─ ncm-api-rs (WTFPL)
```

两个 host 都是**独立 PIE 进程**，不链接进 Flutter/Dart/Rust 进程。

## 2. Flutter 层

### 启动装配

`lib/app/bootstrap.dart`：

1. 初始化窗口、Rust、SQLite、LX、SharedPreferences。
2. 注册嵌入式 native host 许可证条目。
3. 构建 `ProviderContainer`。
4. `runApp` 后读取 `app.mode`，按模式启动 `ModeHostController`。
5. 后台预热 LX 运行时与缓存。

### 皮肤 / 设计语言

- `lib/app/skin/app_skin.dart`：`AppSkinId` 与 `AppSkin` 契约
- `lib/app/skin/app_skin_provider.dart`：持久化 `ui.skin`
- `lib/app/skin/app_skin_registry.dart`：皮肤实现注册表
- `lib/skins/expressive/`：Expressive 皮肤（`design/**` 设计组件/主题/token + `expressive_skin.dart`）
- `lib/skins/spotify/`：Spotify 皮肤（`design/tokens/spotify_tokens.dart`、`design/theme/spotify_theme.dart`、`spotify_skin.dart`）
- 页面按皮肤分层：
  - `lib/pages/expressive/{desktop,mobile}/**`
  - `lib/pages/spotify/{desktop,mobile}/**`
- 业务 Provider 统一收拢到 `lib/features/{online,player,library,home,search,settings,stats}/**`，不放在 `widgets/` 或页面目录
- 共享业务/播放/设置 Provider 与组件位于 `lib/features/**`、`lib/core/**`、`lib/widgets/**`；皮肤页面不直接依赖移动端页面
- 窗口断点唯一定义在 `lib/app/app_size.dart`
- 皮肤可拥有自己的导航外观和页面实现；移动端目的地、路由栈与返回规则由共享导航层管理
- 播放媒体集成位于皮肤外层，切换皮肤不会断开系统媒体会话
- 根节点按 `AppFormFactor` 选择皮肤：移动端 Expressive，桌面端 Spotify
- 桌面 Spotify 皮肤入口统一为 `MockSpotifyShell`（Mock UI 外观 + 真实数据适配），设置项 `spotifyMockPreviewProvider` 控制真实数据 / Mock 预览切换；旧 `SpotifyShell` 保留但不再挂载
- 桌面 Spotify 皮肤的目录、数据接入、功能与遗留项见 `docs/spotify-desktop-skin.md`；重构全过程记录见 `docs/refactor-pages-features-layout-changes.md`

### 模式与运行时

- `lib/app/app_mode.dart`
  - `AppMode { local, subsonic, qq, netease }`
  - 持久化键 `app.mode`
- `lib/widgets/settings/mode_host.dart`
  - `ModeHostController`：启动 / 停止 / 重启 / 切换
  - 切换前暂停播放
  - 读取 host stdout 的 `LAETIBEAT_MUSICAPI_LISTEN=host:port`
  - 随机 loopback 端口 + 随机 Bearer token
  - 健康检查、异常重启、父进程 watchdog
  - 数据目录：`<app_support>/modes/{qq,netease}/`
- `lib/widgets/settings/mode_runtime.dart`
  - `modeRuntimeProvider`：当前模式的 base URL / token
- `lib/widgets/settings/online_settings.dart`
  - 默认音质、LX 后备
  - `onlineBaseUrlProvider` / `onlineTokenProvider` 从 `modeRuntimeProvider` 取值；local / subsonic 为空

### 收藏

- 统一状态入口：`lib/widgets/settings/favorites_provider.dart`。
- 本地艺人 / 专辑 / 歌单：`SharedPreferences` 持久化 id 集合，键为 `library.favorite_artists` / `library.favorite_albums` / `library.favorite_playlists`。
- 网易云：歌曲喜欢、歌单收藏、专辑收藏经当前 sidecar 读取和写入；写入后 invalidate 对应列表 provider。该能力随 1.4.0 发布。
- OpenSubsonic：歌曲 starred 经 `laetibeat_remote` 读取和写入。
- QQ 在线收藏尚未接入。

### 听歌足迹

- 网易云模式的统计入口为听歌足迹：本周 / 本月使用本机 `play_events` 聚合，年度继续读取官方年度报告。
- 聚合入口：`lib/pages/mobile/stats/local_listen_footprint_provider.dart` → FRB `queryListenFootprint` → `laetibeat_core::stats::query_listen_footprint`。
- 统计口径：`source='netease'`；`source_id` 为空表示忽略在线音源每次启动变化的 instance id。纳入 `netease_native` / `netease_lx_fallback` / 历史未知来源，排除 `netease_preview`。
- 周期：周为周日到周六，月为自然月；当前周期在本地午夜自动刷新，最新周 / 月在周日 / 每月 1 日自动进入新周期，历史周期不自动跳转。
- 常听列表读取 `play_events.metadata_json` 的标题、歌手、专辑、封面与时长，支持点击后以当前列表为队列播放；周柱状图使用 `primary` / `tertiary` 高饱和取色。
- 官方 `listen/realtime` 与 `listen/report` 不再作为本周 / 本月数据源。

### 播放与系统媒体会话

- 桌面与移动端统一使用 `lib/core/playback/mpv_audio_backend.dart`（`MpvAudioBackend`，基于 `mpv_audio_kit` / libmpv + FFmpeg）；不再按平台切换引擎。
- 系统媒体会话统一由 `audio_service` 独占：Android 为前台服务 + 常驻通知，Linux 通过 `audio_service_mpris` 暴露 MPRIS。`MpvAudioBackend` 不调用 `Player.setMediaSession`，Android Manifest 用 `tools:node="remove"` 移除 mpv 自带的 `MpvMediaSessionService`。
- `LaetibeatAudioHandler` 把 `playerProvider` 的状态、队列和媒体项桥接到 `audio_service`；通知封面复用曲目封面来源解析，在线音源封面仍使用 HTTPS 目标地址。曲目身份或引擎时长变化时会刷新对应媒体项。
- `lib/core/playback/audio_focus_service.dart` 用 `audio_session` 处理音频焦点、电话/其他应用打断、系统 duck 与耳机拔出。后端通过 `UserPauseSource` 上报“用户主动暂停”，因此打断结束后只在“因打断而暂停”时自动恢复。
- `playWhenReady` 表示播放意图，`stream.completed` 表示单曲结束；`errorStream` 只上报 `EndFileError`，避免 informational `LogError` 触发误切歌。
- **音频效果链**由 `MpvAudioBackend` 统一管理（`lib/core/playback/audio_effects.dart` 定义可选能力接口，`lib/features/settings/*_settings.dart` 持久化并在启动时由 `PlayerNotifier` 读取应用）。滤镜顺序：淡入 → 动态响度（Loudnorm）→ 十段均衡器 / MSEB（互斥）→ 低音增强 → 声场效果 → 压缩器 → 限幅器 → 淡出。
  - 十段均衡器：`EqualizerEffect` 10 段（31/62/125/250/500/1k/2k/4k/8k/16k Hz，±12 dB），每页 5 段可左右滑动；预设 Flat / Bass Boost / Vocal / Treble Boost。
  - MSEB 风格调音：10 个滑块映射到低架/峰值/高架滤波器（含整体冷暖近似），预设 Flat / Vocal / Warm / Bright；与十段均衡器互斥。
  - 响度归一：ReplayGain `track / album` 模式 + 预增益 / 无标签回退；动态模式使用 `LoudnormEffect`（默认目标 -16 LUFS、真峰值 -1.5 dBTP），两者互斥。
  - 低音增强：`VirtualbassEffect`（cutoff 250Hz，强度 0.5～3.0）。
  - 声场效果（三者互斥）：立体声扩展 `ExtrastereoEffect`；空间氛围 `StereowidenEffect` + 轻量 `AechoEffect` 早期反射；环绕声 `SurroundEffect` stereo → 5.1（立体声设备会被 mpv 下混）。
  - 动态与失真控制：`AcompressorEffect` 压缩器 + `AlimiterEffect` 限幅器；MSEB/空间氛围/低音增强开启且未显式启用用户限幅器时自动追加默认限幅保护。
  - 淡入淡出：`AfadeEffect`（淡入 `qua` / 淡出 `tri`），最大 5 秒；改为滤镜实现后不再用 `PlaybackFadeController` 修改音量，也不会覆盖音量滑块。
  - 配置入口：移动端与 Expressive 桌面端“播放与音效”设置页；Spotify 桌面皮肤设置页目前仅保留淡入淡出与时长入口，未挂载上述扩展 DSP 面板。
- **无缝播放（Gapless）**：使用 `mpv_audio_kit` 的 `Gapless.weak` + `setPrefetchPlaylist(true)`；`PlayerNotifier` 预解析并追加下一首到 mpv 播放列表（通过 `token` 关联自动切歌事件），支持本地 / Subsonic / 网易云 / QQ / 洛雪后备；自动切歌会同步 `currentIndex`、会话统计、通知与网易云 scrobble；队列 / 随机 / 循环变更时立即撤销旧预取并重新预装载。单曲循环不预装载。
- **网络与解析容错**：
  - mpv 默认网络设置：超时 15s、缓存 10min / Demuxer 64MiB 前向 + 16MiB 回退 / 预读 5s、`forceSeekable`、`stream-lavf-o reconnect_delay_max=30`；依赖 `mpv_audio_kit` 自带 HTTP 断线重连（最多 5 次、Range 续传）。
  - 应用层：在线直链解析 / 打开 / 断点恢复失败指数退避重试（最多 3 次，间隔 500 / 1000 / 2000ms，重试时重新解析并清除洛雪直链缓存），全部失败后才自动跳过下一首。
  - 网易云 / QQ sidecar 未就绪时 `ModeHostController.waitUntilReady()` 等待启动；洛雪 `warmUp()` 可重试、跳过已 ready 源，`_resolveOnlineLxFallback` 等待 60s；洛雪直连与后备统一 `enforceHttps: true` 走 HTTPS-only 转发代理。
  - 鲁棒性限制：长曲目预取仍依赖打开时的直链有效期；后续可接入 `SourceResolver` 在真正打开 / 打开失败时刷新直链。
- **USB DAC / 独占输出**：暂不实现。`mpv_audio_kit` 提供 `setAudioExclusive` / `setAudioDriver` / `setAudioSampleRate` / `setAudioFormat` / `setAudioChannels` / `setAudioSpdif` 等能力：Windows WASAPI、macOS CoreAudio 可真正独占；Linux PipeWire 仅排他输出、仍可能重采样；Android `aaudio` 仅在 low-latency + Android 8.1+ 支持设备上请求独占，`audiotrack` 忽略；iOS 无效。后续如实现，建议按平台提示能力边界并补驱动、采样率/格式、缓冲区、直通等设置。
- **全屏播放页 Accent Canvas**：移动端全屏播放页通过 `PlaybackCoverScope(accentCanvas: true)` 从封面主色派生背景；亮色模式使用 HCT tone `24..76` 并按亮度选择黑/白前景，暗色模式使用 tone `18..34` 且固定白色前景，黑白封面使用中性灰（亮 `#E5E5E5` / 暗 `#1E1E1E`）。`_accentCanvasScheme` 将容器角色重映射为前景色叠加层：`surfaceContainerLow / Container / High / Highest` 为 8% / 14% / 20% / 26%，`secondaryContainer` 18%，`primaryContainer` 22%，`tertiaryContainer` 26%；暗色 Accent Canvas 的上一曲/下一曲使用 `surfaceContainerHigh`、播放/暂停使用 `surfaceContainerHighest`，前景为 `onSurface`。底部传输控制区不再套外层大圆角容器。

### 移动端导航

- `MaterialApp` 的 root Navigator 是唯一移动端页面栈；`MobileShell` 在 Navigator 外层管理底部导航和 MiniPlayer。
- 一级目的地统一为 **首页 / 搜索 / 媒体库**，由 `AppMode.mobileDestinations` / `mobileInitialDestination` 提供；所有模式结构一致。
- 搜索是一级 Shell 目的地，不再 push 搜索页面；`MobileShellPage` 用 `IndexedStack` 保留三个一级页面状态。
- 重复点击当前 tab：首页 / 媒体库回到顶部，搜索聚焦搜索框。
- 详情、设置、搜索结果和全屏播放器仍 push 到同一 root Navigator；底栏只在一级页面（Shell 根路由）显示。
- `MobileNavigatorObserver` 观察 root 页面栈并驱动 Shell chrome 显示；未知命名路由不再回退成首页。
- 底栏使用 `material_3_expressive` 的 `M3ENavigationBar`（64dp、标签常显、pill indicator）；不随滚动隐藏。
- 键盘打开时底栏和 MiniPlayer 一起隐藏；搜索返回先收键盘，再回到上一个一级 tab。
- 有正在播放的曲目时，MiniPlayer 在普通内容页面显示，不依赖底部导航栏是否显示。
- MiniPlayer 当前为 80dp 播放器 shelf：封面、标题/歌手、上一首/播放暂停/下一首、2dp 进度线；点击或上拉打开现有全屏播放页。
- `/settings` 及其子路由隐藏 MiniPlayer；全屏播放器视觉上不显示 MiniPlayer，但在播放器 route 展开期间通过 `Offstage` 保持其 State 挂载，避免上拉拖动中途卸载组件导致手势回调访问失效 `context` 或透明 route 无法 pop；减少动画设置缓存在 `didChangeDependencies`，折叠完成后正常 pop 路由。
- 页面通过 `AppBottomInsetScope` 获取当前可见底部 chrome 的高度；没有底部导航时，MiniPlayer 仍保留系统底部安全区。
- 后续 UI 皮肤可以改变导航栏和页面外观，但必须复用相同的目的地状态、root 路由栈和返回语义，不创建第二套移动端 Navigator。
- Phase 2 已实现：MiniPlayer 上拉时通过共享 `PlayerSurfaceController` 驱动一张 top-anchored 的整页播放器上移；最外层 sheet 顶边跟手上移、底边在拖动前 30% 内快速下移覆盖导航栏，并通过 `PlaybackCoverScope` 使用封面派生取色作为不透明背景。由于 Shell 的导航栏位于 Navigator 之上，播放器 route 不能直接覆盖它，Shell 会按同一 `bottomProgress` 裁剪导航栏可见高度，使其视觉上被 sheet 覆盖。MiniPlayer shelf 作为页面头部从拖动开始逐渐淡出，进度 0.88 时完全透明；全屏内容从 0.30 开始淡入，0.50 到 30%，1.00 到 100%，后半段持续渐显。导航栏保持固定。展开使用 M3E spatial spring（`expressiveSpatialDefault` / 收起 `expressiveSpatialFast`），sheet 顶部圆角 24dp → 0、底部圆角 8dp → 0，并支持系统减少动画。封面作为全屏页的一部分随页面上移，不再使用独立共享封面层。MiniPlayer 与全屏封面共用 `coverShapeProvider`。全屏播放页内容区（底部控制区除外）可下拉收起；系统返回与播放页退出按钮也可回到 mini。队列第三 detent 从全屏页底部展开，使用 `M3EReorderableDismissibleList`：左滑仅移除队列项，右滑移至下一首播放，长按拖动排序；当前项删除后自动播放下一首。横向滑动切歌确认不做。播放页与歌词页基础布局保持不变，底部传输控制区不套外层大圆角容器。

### UI

- 移动端设置分为外观、播放与音效、音乐库与歌词、音源与账号、存储与缓存、关于六类；“播放与音效”包含均衡器、MSEB、响度均衡、低音增强、声场效果、动态与失真控制、无缝播放、淡入淡出。
- 音源与账号设置合并模式切换、在线服务状态、账号登录/退出、音质和 LX 后备；Subsonic 与 LX 的详细配置保留在来源管理。
- 设置页面使用 `AppPageBar.settings`：紧凑二级页标题栏，仅显示返回键和标题。
- 桌面端设置与移动端分类对齐：外观、播放器与音频、内容、音源与账号、储存、关于；QQ 音乐暂缓接入。
- 搜索：在线源跟随当前 `AppMode`
- 在线歌单 / 专辑 / 榜单详情：`lib/pages/mobile/library/online/`
- 网易云首页（已合并到 `main`）：`online_home_content.dart` 固定为今日推荐 → 推荐歌单 → 私人 FM → 雷达歌单 → 为你推荐 → 个性化推荐 → 排行榜。
- 私人 FM：标题在容器外；容器内顶部为默认 / 熟悉 / 探索 / 场景单选按钮组；场景通过 bottom sheet 选择 42 个 submode；展示封面、歌名、歌手 - 专辑、当前 / 总时长和只读进度。
- 为你推荐：心动模式 / 相似歌曲共用当前歌曲种子；心动走 `onlineIntelligence`，相似走 `onlineSimilarSongs`；通过顶部按钮组切换。
- 首页已移除六卡快捷入口、动态剩余 block 轮播和旧雷达大卡 Carousel。
- 今日推荐详情页复用媒体库在线歌单详情的 `OnlineTracksScaffold` 与 `AppPageBar.detail`。
- 今日推荐“收藏为歌单”：Flutter 命名后调用 FRB `onlineCreateNeteasePlaylist`；Host `/api/v1/playlist/create` 调 `playlist_create` 建单、`playlist_tracks` 批量加歌，加歌失败时 `playlist_delete` 回滚。
- 推荐歌单 / 雷达歌单 / 个性化推荐的聚合详情页复用媒体库创建/收藏歌单集合页的 `AppPageBar.subpage` 与网格 / 列表样式。

## 3. Rust 层

### `laetibeat_online`

统一在线客户端，保留给两个 host 使用：

- `HttpClient`：reqwest blocking，HTTPS-only（loopback 例外）、最多 5 跳重定向、远程不跨 host、25s 超时。
- `model.rs`：兼容 DTO → `OnlineTrack` / `OnlinePlaylist` / ...；封面 URL 统一升级 HTTPS。
- `musicapi.rs`：搜索、歌单、专辑、榜单、热门、直链、歌词、音质、扫码登录、平台状态、退出、最近播放、网易云收藏。
- `laetibeat_flutter/rust/src/api/online.rs`：FRB facade。
- `native_mode_probe`：可分别指向两个 host 做本地联调。

### `laetibeat_core::stats`

- 播放统计使用 `play_events` 作为事件源、`track_stats` 作为聚合缓存。
- schema v2 为 `play_events` 增加 `playback_origin` 与 `(source, started_at)` 索引；来源包含 `netease_native` / `netease_lx_fallback` / `netease_preview` 等。
- `query_listen_footprint` 按时间段返回总时长、播放 / 去重数、听歌天数、每日汇总和 Top 20 常听歌曲。

### 播放解析

`lib/widgets/player/player_provider.dart`：

1. `source == netease/qq` → `onlineResolveAudio`
2. 在线 URL 解析失败且非登录错误时，开启 LX 后备则按 `onlineLxPlatform(source)` 映射 `wy` / `tx` 并调用 LX 解析。
3. 网易云 URL 响应带 `is_preview` 时，开启 LX 后备则优先解析完整音源；后备失败会报错，不播放试听片段。关闭后备时保留试听 URL，并把试听状态传给播放器。
4. 返回 `PlaybackTrack(uri, headers, enforceHttps: true, playbackOrigin: ...)`；完整在线音源、试听状态与播放来源随响应传递，并写入本地统计。
5. **在线 ↔ 洛雪音质统一**：洛雪后备继承在线默认音质并映射为洛雪质量阶梯：`standard/auto → 128k`，`high → 320k → 128k`，`lossless → flac → 320k → 128k`，`hires/master → flac24bit → flac → 320k → 128k`。洛雪直连默认音质支持 `128k / 320k / flac / flac24bit` 四档，搜索/歌单元数据与曲目标签区分 `flac` 与 `flac24bit`（Hi-Res FLAC 24bit）。下载功能已完成网易云双下载接口、洛雪后备与 SAF/桌面写入方案评估，当前暂缓实现。

音频 URL 经 `lib/core/playback/online_audio_https_proxy.dart`：

- 仅绑定 loopback
- 随机 token 路径
- 升 HTTP → HTTPS，拒绝 HTTPS → HTTP
- 支持 Range / If-Range / headers

## 4. Online hosts

### `laetibeat_qq_host`

- 依赖 `QQMusicApi-rs`（GPL-3.0-only）
- 搜索 / URL / 歌词 / 二维码登录 / Credential
- 兼容端点：歌单、专辑、推荐、榜单、热门、平台状态、退出

### `laetibeat_netease_host`

- 依赖 `ncm-api-rs`（WTFPL）
- 搜索 / URL / 歌词（原词、翻译、罗马音）/ 二维码登录 / Cookie
- 登录后读取网易云最近播放歌曲（并可按最近歌曲 `ar` 聚合最近艺术家 `/api/v1/user/recent/artists`）；账号私有结果不进入 host 响应缓存
- 登录后支持歌曲喜欢、歌单收藏、专辑收藏、歌手关注的读取与写入
- 歌单接口：创建（支持空歌单）、更新名称/简介、删除、歌曲增删；编辑详情时保留未传字段并转义 JSON 字符串
- 首页/浏览新增：曲风列表 `/api/v1/style/list`、最新专辑 `/api/v1/album/newest`、全部新碟 `/api/v1/album/new`（地区/分页/total）
- 曲目映射补充 `artist_id`（第一作者 id），供桌面艺术家卡片与跳转使用
- 网易云原生全曲播放会话结束或切歌时，收听达到 30 秒或曲目时长一半后，通过 host 提交 `startplay` 与 `play`；试听片段和 LX 后备播放不提交官方统计，但仍写入本机 `play_events` 供听歌足迹使用
- eapi 游客 token 注册；`song_url_v1` 失败时回退旧 `br` 接口
- 兼容端点同上

两个 host 都：

- 仅绑定 loopback
- Bearer token 常量时间比较
- 请求体上限 4 MiB
- 无 CORS
- 访问日志只记录 method/path/status/duration
- 父进程退出后自动退出

## 5. 安全边界

| 边界 | 策略 |
|---|---|
| 本机 host | 仅 `127.0.0.1`；无 token 拒绝非 loopback 监听 |
| 重定向 | 最多 5 跳；不允许 HTTPS→HTTP；远程不跨 host |
| Cookie / Credential | 仅 host 持久化；App 只读 `has_cookie` |
| 日志 | method/path/status/duration，不含 query/body |
| Token | 每次启动随机，不落盘 |

## 6. 构建与打包

### Android

`android/app/build.gradle.kts`：

- `buildRustOnlineHosts*` 按 ABI 构建两个 host
- arm64-v8a / armeabi-v7a / x86_64
- NDK clang，PIE，strip
- 输出 `jniLibs/<abi>/liblaetibeat_qq_host.so` / `liblaetibeat_netease_host.so`
- 16KB / 4KB LOAD 对齐
- `extractNativeLibs=true` + `useLegacyPackaging=true`
- `MainActivity` 通过 MethodChannel 提供 `nativeLibraryDir`

### Linux

`linux/CMakeLists.txt`：

- cargo 构建两个 host
- 安装到 `bundle/lib/laetibeat_qq_host` / `laetibeat_netease_host`
- `ModeHostController` 从 `Platform.resolvedExecutable` 推导路径
- `linux/runner/CMakeLists.txt` 将 `gcc_s` 放在 `flutter` 之前，并启用 `--no-as-needed`，避免 LuaJIT 把 `_Unwind_RaiseException` 绑定到 Flutter 的 unwinder，导致 libmpv 的 Lua 脚本异常处理时 SIGSEGV
- `linux/runner/my_application.cc` 关闭 GTK 窗口装饰，注册 `laetibeat/window` MethodChannel，处理最小化 / 最大化 / 关闭 / 标题栏拖拽

### Host 生命周期

- App 首帧后按 `app.mode` 启动
- 读取 `LAETIBEAT_MUSICAPI_LISTEN=host:port`
- 健康检查 `/laetibeat/health`
- 异常退出自动重启最多 2 次
- `LAETIBEAT_MUSICAPI_PARENT_PID` watchdog：App 进程退出后 host 自动退出

## 7. 测试

- Flutter：`flutter analyze` / `flutter test`
- Rust：`cargo test --workspace`
- Native 联调：`native_mode_probe` 分别指向 QQ / 网易云 host
- CI host 矩阵：Linux + Android arm64/armv7/x86_64
- 真机：模式启动、DNS、搜索、播放、force-stop 清理

## 8. 相关文档

- `docs/native-modes-migration.md`：native 设计、N0–N6、验收；已合入 main
- `docs/spotify-desktop-skin.md`：Spotify 桌面子系统目录、数据接入、功能与遗留项
- `docs/refactor-pages-features-layout-changes.md`：`refactor/pages-features-layout` 从重构到当前的全部增删改查与回退记录
- `docs/mode-pages.md`：各音源模式的导航与页面内容矩阵
- `PLAN.md`：当前计划与历史里程碑
- `TODO.md`：工程债与待办
- `CHANGELOG.md`：已发布版本说明
- `THIRD_PARTY_NOTICES.md`：第三方许可与 native host 源码入口
