# Laetibeat 播放引擎替换评估：media_kit / just_audio → mpv_audio_kit

> 评估日期：2026-12-10
> 评估范围：`laetibeat_flutter/lib/widgets/player/`、`laetibeat_flutter/lib/core/playback/`、`laetibeat_flutter/lib/app/bootstrap.dart`、Android/iOS 平台配置，以及 `mpv_audio_kit 0.8.1` 的公开 API/文档
> 评估方式：仅阅读代码与文档，未修改任何业务代码。凡不能从代码或公开文档直接确认的结论，均标注「需要进一步验证」。
>
> **实施结果（2026-12-14）**：本评估给出的“暂不替换”建议已被产品决策覆盖，实际采用了文中方案 B / 路线 A 的完整版本：
>
> - 全平台统一 `MpvAudioBackend`（`mpv_audio_kit`），删除 `MediaKitBackend` 与 `JustAudioBackend`；
> - `audio_service` 继续独占系统媒体会话，桌面新增 `audio_service_mpris` 暴露 MPRIS；mpv 自带 `MediaSession` 保持关闭；
> - 新增 `AudioFocusService` 用 `audio_session` 补齐焦点、打断、duck 与耳机拔出；
> - 评估中提到的三个现存问题均已修复：桌面音量刻度、码率单位、iOS `UIBackgroundModes`；
> - Android 真机已验证：划掉 App 后后台继续播放、自动切换下一首正常；Linux MPRIS 与桌面完整播放链路待 Spotify 桌面 UI 完成后手测。
>
> 下文保留评估当时的原始分析，用于追溯风险判断；其中“现状”章节描述的是迁移前的代码结构。

---

## 0. 结论摘要（历史，已被实施结果覆盖）

1. **当前不建议替换播放引擎；尤其不建议“只替换移动端”。**
   - Android 端现有 `audio_service` 会把 FlutterEngine 放进 `FlutterEngineCache`，Activity 销毁时不销毁引擎（`AudioServiceFragmentActivity.shouldDestroyEngineWithHost() == false`），所以项目已验证的“划掉 App 后继续播放”成立。
   - `mpv_audio_kit` 明确要求“保持引擎存活”才能做到同样的事：README 原文是 “Pressing Back on the root route, or swiping the app away from recent apps, can destroy the Flutter engine and stop its players. To keep playing after the activity closes, keep the engine alive, cached or run by a service.” 它的 Android 服务是 Media3 `MediaSessionService`，且**没有** `MediaButtonReceiver` 冷启动路径。
   - 也就是说，**移动端替换不是“换个引擎”，而是要把已经验证过的后台保活/通知链路重新做一遍**。这是当前最大的硬风险。
2. **当前最值得换的理由并不成立。**
   - 本地扫描器只接受 `mp3 / flac / m4a / wav`（`laetibeat_core/src/scanner.rs:226`），这四种 `just_audio`（ExoPlayer/AVPlayer）都能放；mpv 的格式广度在当前产品里没有直接收益。
   - 桌面端最想要的 MPRIS，项目里已经有完整实现 `lib/widgets/integration/linux_mpris.dart`（462 行），只是未接线；不需要为此替换引擎。
   - 均衡器目前只有 Android 设置页在用，桌面设置页仍是占位；10/31 段 EQ 是 TODO，不是当前需求。
3. **“只换移动端”是三个选项里性价比最差的。**
   - 它承担了最高的后台/通知回归风险；
   - 却保留了桌面 `media_kit`，仍然是两套引擎封装；
   - 收益主要是未来才需要的格式广度、iOS 统一、设备信息，而不是当前用户痛点。
4. **推荐方案 C：暂不替换，保留 `PlaybackBackend` 抽象，等触发条件出现再迁移。**
   - 如果将来一定要上 `mpv_audio_kit`，正确顺序是**先桌面试点**（无 Android 保活问题，可验证包稳定性），**再移动端**；移动端必须先解决“引擎保活”或明确接受“划掉即停”。
   - 移动端还有一条低风险路线：**保留 `audio_service` + `audio_session`，只把 `just_audio` 换成 mpv 引擎，并关闭 mpv 自带的 media session**（`setMediaSession(null)`）。这样通知、队列、保活、焦点逻辑全部沿用已验证代码，只换取 mpv 的格式/EQ 能力；但需要真机验证“无 mpv session 时后台是否仍稳定”。
5. **评估过程中发现 3 个与替换无关、但应单独修的现存问题：**
   - **桌面音量刻度疑似错误**：`MediaKitBackend.setVolume` 把 0..1 传给 media_kit，而 media_kit 的 `setVolume` 是 0..100（默认 100）。按静态代码推断，桌面最大音量只有 1%，需要真机/桌面确认。
   - **码率单位疑似错误**：`PlaybackBackend.audioBitrateStream` 注释写 Kbps，UI 也按 `kbps` 显示；media_kit 的 `audio-bitrate` 和 mpv_audio_kit 的 `audioBitrate` 都是 bps。需要确认是否一直显示大了 1000 倍。
   - **iOS 后台播放未配置**：`ios/Runner/Info.plist` 没有 `UIBackgroundModes`，当前 `just_audio` 在 iOS 上也无法后台播放；这与是否替换无关，属于现有缺口。

---

## 1. 现状：播放层由谁负责（迁移前结构）

### 1.1 分层结构

```text
UI / 业务
  └─ PlayerNotifier (player_provider.dart)
       ├─ 队列、上一首/下一首、随机/重复
       ├─ 在线 URL 解析、LX 后备、URL TTL 缓存
       ├─ 淡入淡出（PlaybackFadeController）
       ├─ 播放统计 / scrobble
       └─ PlaybackBackend（唯一引擎接口）
            ├─ MediaKitBackend   (桌面, libmpv via media_kit)
            └─ JustAudioBackend  (移动, just_audio + audio_service + audio_session)
```

注入点在 `lib/app/bootstrap.dart:106-109`：

```dart
final playbackBackend = switch (formFactor) {
  AppFormFactor.desktop => MediaKitBackend(),
  AppFormFactor.mobile => JustAudioBackend(),
};
```

Android 额外在 `bootstrap.dart:123-146` 初始化 `AudioService`，把 `LaetibeatAudioHandler` 挂到全局 `playerProvider` 上。桌面没有等价的媒体会话初始化，`mediaSessionServiceProvider` 始终是 `NoopMediaSessionService`（`lib/core/services/media_session_service.dart:19-25`），`linux_mpris.dart` 未接线。

### 1.2 `PlaybackBackend` 接口

`lib/widgets/player/playback_backend.dart:70-127` 定义了 13 个能力：

| 类别 | 成员 |
|---|---|
| 状态流 | `positionStream`、`durationStream`、`playingStream`、`completedStream`、`phaseStream`、`bufferedPositionStream`、`errorStream` |
| 输出信息 | `audioDeviceStream`、`audioDevicesStream`、`audioParamsStream`、`audioBitrateStream`、`setAudioDevice` |
| 控制 | `open`、`play`、`pause`、`onPauseRequested`、`seek`、`setVolume`、`stop`、`dispose` |

这个抽象本身是干净的：上层不直接依赖 media_kit / just_audio 的类型。替换引擎的主要工作会集中在这里，而不是 `player_provider.dart` 的队列/业务逻辑。

### 1.3 桌面：`MediaKitBackend`

`playback_backend.dart:137-258`。

| 能力 | 实现 |
|---|---|
| 初始化 | `MediaKit.ensureInitialized()` |
| 播放源 | `mk.Media(uri, httpHeaders: ...)` |
| 进度/时长/播放状态 | `stream.position` / `stream.duration` / `stream.playing` |
| 完成 | `stream.completed.where((done) => done)` |
| 阶段 | `stream.buffering ? buffering : ready` |
| 缓冲 | `stream.buffer` |
| 错误 | `stream.error` |
| 设备 | `stream.audioDevice(s)` → `AudioDeviceInfo(name, description)` |
| 参数/码率 | `stream.audioParams` / `stream.audioBitrate` |
| 音量 | `setVolume(volume.clamp(0.0, 1.0))` |
| HTTPS-only | 先 `OnlineAudioHttpsProxy.register()`，再播放 proxy URL |

注意两点：

- `phaseStream` 只有 `buffering` / `ready` 两态，没有 `idle` / `loading` / `completed` / `error`；后两者由 `player_provider` 根据完成事件和错误流另行设置。
- 音量刻度问题见 §7.1。

桌面**没有**媒体会话：没有 MPRIS、没有 SMTC、没有锁屏信息。现有 `linux_mpris.dart` 是完整实现，但 `bootstrap.dart` 没有实例化它。

### 1.4 移动：`JustAudioBackend` + `LaetibeatAudioHandler`

`JustAudioBackend`（`lib/core/playback/just_audio_backend.dart`）：

| 能力 | 实现 |
|---|---|
| 引擎 | `ja.AudioPlayer`，挂 `AndroidEqualizer` |
| 音频会话 | `AudioSession.instance.configure(AudioSessionConfiguration.music())` |
| 中断 | `interruptionEventStream`：`pause` 时暂停，结束后按 `AudioInterruptionResumeIntent` 决定是否恢复；`duck` 时把音量乘 0.2 |
| 拔耳机 | `becomingNoisyEventStream` → 暂停，并记录为用户主动暂停 |
| 进度/时长/状态 | `positionStream` / `durationStream`（过滤 0）/ `playingStream` |
| 完成 | `processingState == completed` |
| 阶段 | `ProcessingState` 五态映射 |
| 缓冲 | `bufferedPositionStream` |
| 错误 | `errorStream` |
| 设备/参数/码率 | 全部返回空流；`setAudioDevice` 空实现 |
| 打开 | `setAudioSource(AudioSource.uri(..., headers: ...))` |
| HTTPS-only | 同桌面，先过 `OnlineAudioHttpsProxy` |
| 音量 | `(userVolume * duckFactor).clamp(0,1)` |
| 均衡器 | Android 系统 `AndroidEqualizer`，5 段，频段由设备决定 |

`LaetibeatAudioHandler`（`lib/core/playback/laetibeat_audio_handler.dart`）负责 Android 媒体通知/锁屏：

- 监听 `playerProvider`，同步 `MediaItem`（标题/艺术家/专辑/时长/`artUri`）、队列、播放状态、`repeatMode`、`shuffleMode`、`bufferedPosition`、错误信息；
- 封面走 `trackCoverProvider` 取字节，写临时文件后作为 `artUri`；
- 队列引用比较做了 O(1) 优化，避免长队列每秒重算；
- 位置更新节流到 1 秒；
- 命令：`play` / `pause` / `stop` / `seek` / `skipToNext` / `skipToPrevious` / `fastForward` / `rewind`，全部转给 `playerProvider`。

Android 平台配置：

- `MainActivity` 继承 `AudioServiceActivity`（`android/app/src/main/kotlin/com/otimeum/laetibeat/MainActivity.kt`）；
- Manifest 声明 `com.ryanheise.audioservice.AudioService`、`MediaButtonReceiver`、前台服务权限（`android/app/src/main/AndroidManifest.xml:41-50`）；
- `AudioServiceConfig` 设置了通知频道、单色小图标 `drawable/ic_stat_playback`、封面 512 缩放、暂停时保留前台服务（`bootstrap.dart:129-141`）。

这些是“已验证”的资产，不是随手可替换的样板代码。

### 1.5 在线 URL / HTTPS-only / Headers

`OnlineAudioHttpsProxy`（`lib/core/playback/online_audio_https_proxy.dart`）做三件事：

1. 把 `http://` 规范化为 `https://`（`OnlineAudioUrlPolicy.normalize`）；
2. 本机 loopback 起一个带随机 token 的 HTTP 转发器，透传 Range / If-Range / UA / Accept；
3. 上游重定向只允许 HTTPS，拒绝降级（`resolveRedirect`）。

两端 `open()` 的逻辑一致：`enforceHttps == true` 时先注册 proxy，拿到 loopback URL 后播放；否则直接把 `headers` 交给引擎。替换到 `mpv_audio_kit` 后**这套逻辑仍然需要保留**，因为它是应用层的安全策略，不是引擎能力。

### 1.6 音量与淡入淡出

`PlaybackFadeController`（`lib/core/playback/playback_fade_controller.dart`）工作范围是 0..1，每 40ms 一步，通过 `backend.setVolume` 写引擎。`player_provider` 在 open 前把音量降到 0、起播后 fade 到 1、曲末 fade 到 0。

因此任何新后端的 `setVolume` 都必须接受 0..1，再自行映射到引擎刻度。`mpv_audio_kit` 的刻度是 0..100（`PlayerStream.volume` 文档：0..1000，100 为 unity），需要乘 100。

### 1.7 均衡器

`AudioEffectsController`（`lib/core/playback/audio_effects.dart`）只有三个方法：

- `getEqualizerBands()`：返回当前后端实际提供的频段；
- `setEqualizerEnabled(bool)`；
- `setEqualizerBandGain(index, gainDb)`。

`JustAudioBackend` 用 Android 系统 EQ，频段数和中心频率由设备决定；桌面 `MediaKitBackend` 未实现该接口。移动端设置页按“后端返回几个频段”动态渲染，所以频段集合变化会直接影响已保存的增益索引。

### 1.8 平台配置现状

- Android `minSdk = 24`，与 `mpv_audio_kit` 的 Android 7.0（SDK 24）要求一致。
- iOS `IPHONEOS_DEPLOYMENT_TARGET = 13.0`（`ios/Runner.xcodeproj/project.pbxproj:363,489,540`）；`mpv_audio_kit` 要求 iOS 15.0。
- iOS `Info.plist` 没有 `UIBackgroundModes`，当前就不支持后台播放。
- Flutter 3.50.1 / Dart 3.14.0，满足 `mpv_audio_kit` 的 Flutter 3.38.10+；iOS 构建要求 3.47.4+，也满足。

---

## 2. `mpv_audio_kit 0.8.1` 能力核对

### 2.1 基本事实

| 项 | 结论 |
|---|---|
| 版本/发布时间 | 0.8.1，2026-11-29 发布（评估时约 10 天前） |
| 许可 | BSD-3-Clause；内置 libmpv 为 LGPL-3.0-or-later |
| 引擎 | libmpv 0.42.0 + FFmpeg |
| 平台 | Android / iOS / macOS / Windows / Linux / web / Android TV / tvOS / Wear OS / Tizen / webOS / HarmonyOS |
| 最低版本 | Android 7.0（SDK 24）、iOS 15.0、Linux glibc 2.31、Windows 10、macOS 12 |
| 包体 | Android 8.0–8.5MB/ABI，Linux 8.7–8.9MB，iOS 7.6MB |
| 构建 | 通过 Dart build hooks（`code_assets` / `hooks`）在构建时下载对应 libmpv 并校验 SHA-256；首次构建需要网络 |
| 成熟度 | 2026-03 创建，约 9 个月、63 个版本、0.8.x；pub.dev 59 likes、160 points、约 5.36k 下载；单一维护者 |

成熟度不是“不能用”，而是“作为核心播放层，升级/回归/长期维护风险显著高于 media_kit 与 just_audio”。需要把它当成一个需要持续跟进的依赖，而不是一次性接入。

### 2.2 播放与状态流映射

`mpv_audio_kit` 的状态流比现有接口更完整，绝大多数可以直接映射：

| `PlaybackBackend` | `mpv_audio_kit` | 备注 |
|---|---|---|
| `positionStream` | `stream.position` | 直接 |
| `durationStream` | `stream.duration` | 需过滤 `Duration.zero` |
| `playingStream` | `stream.playWhenReady` | **不要用 `stream.playing`**：它是实际出声状态，seek/buffering 时会抖；`playWhenReady` 才是播放/暂停意图 |
| `completedStream` | `stream.completed.where((v) => v)` | `completed` 是生命周期标志；`endFile` 是每次文件结束（含 stop/error），不要混用 |
| `phaseStream` | `stream.playbackState` | `MpvPlaybackState` 的 `idle/loading/buffering/playing/paused/completed` 可映射到现有 `idle/loading/buffering/ready/ready/completed`；错误仍走 `errorStream` |
| `bufferedPositionStream` | `stream.buffer` 或 `stream.bufferDuration` | `buffer` 是“已缓冲到的绝对时间戳”，与现有 `media_kit.stream.buffer` 语义一致 |
| `errorStream` | `stream.error` | 类型化 `PlayerError`，取 `message` |
| `audioDeviceStream` | `stream.audioDevice` | `Device.name/description` |
| `audioDevicesStream` | `stream.audioDevices` | 直接 |
| `audioParamsStream` | `stream.audioParams`（解码端）或 `stream.audioOutParams`（输出端） | 现有桌面用解码端；保持一致选 `audioParams` |
| `audioBitrateStream` | `stream.audioBitrate` | 单位是 **bps**；现有接口注释是 Kbps，需除以 1000 |
| `setAudioDevice` | `setAudioDevice(Device...)` | id/name 语义与 media_kit 接近 |
| `open` | `open(Media(...), play: ...)` | `Media` 支持 `httpHeaders`、`extras`、`start`、`httpChunkSize` |
| `play/pause/seek/stop/dispose` | 同名 | `stop()` 会清空播放列表；本项目每次只 `open` 一首，无影响 |
| `setVolume` | `setVolume(0..100)` | 上层 0..1 → 乘 100；mpv 音量曲线是 cubic，淡入淡出手感会与 just_audio 不同 |

### 2.3 媒体会话

`MediaSession` 覆盖：

- iOS/macOS：Now Playing、Control Center、锁屏；
- Android：媒体通知（Media3 `MediaSessionService`，前台服务类型 `mediaPlayback`）；
- Windows：SMTC；
- Linux：MPRIS；
- Web：`navigator.mediaSession`；
- HarmonyOS：AVSession。

能力细节：

| 能力 | 支持情况 |
|---|---|
| 标题/艺术家/专辑/时长 | `title/artist/album/duration` 覆盖；`null` 回退到文件 tag 或 `Media.extras` |
| 封面 | `MediaSessionArtwork.embedded` / `.uri(Uri)` / `.custom(CoverArt)` / `.none`；`.custom` 接受原始字节 + MIME，正好接现有 `trackCoverProvider` |
| 通知按钮 | 默认 play/pause/play-pause/next/previous/seek；可加 stop/fastForward/rewind/setRepeatMode/setShuffle/setPlaybackRate/like |
| 命令回传 | `stream.mediaSessionCommands` 发出 `SeekTo` / `Next` / `Previous` / `Play` / `Pause` 等；`autoApplyPlaylistNavigation` 默认 true，会直接调 `player.next()/previous()` |
| 音频焦点/中断 | `InterruptionPolicy.pauseAndResume`（默认）/`pauseOnly`/`keepPlaying`；Android `mixWithOthers` |
| 拔耳机 | 始终暂停 |
| 通知点击 | 需要进一步验证是否默认回到 App |
| 通知频道/小图标/封面缩放 | 公开 API 未暴露；`MediaSession` 与 `PlayerConfiguration` 都没有相关字段。当前项目的自定义频道名、`ic_stat_playback`、512 封面缩放预计无法直接保留；需要进一步验证插件资源与可配置性 |
| 队列 | `MediaSession` 只承载当前曲目元数据；没有 `audio_service` 的 `queue.add(...)` 等价 API。若未来要 Android Auto 浏览队列，需要把队列放进 mpv 的 playlist，或接受只有当前曲目 |
| 单进程限制 | 一个进程同时只能有一个 `Player` 拥有活动会话；第二个会抛 `MediaSessionException` |

### 2.4 网络、缓存、Headers、SourceResolver

- `Media.httpHeaders`：每个条目独立，HLS 分片也带；与现有 `PlaybackTrack.headers` 对齐。
- `setCache(CacheSettings)` / `setDemuxer(DemuxerSettings)`：可控制缓存时长、内存/磁盘、断流暂停阈值；比 media_kit 暴露得更细。
- `setNetworkTimeout` / `setTlsVerify` / `setTlsCaFile` / `setHttpProxy` / `setCookies`：覆盖自建服务器/私有 CA 场景。
- 断线重连：HTTP 断流按 0/1/3/7s 重试，最多 5 次；HLS 分片单独重试。
- `SourceResolver`：每次条目打开前回调，可返回新的流 URL；适合“队列里的 URL 会过期”的场景。
- `httpChunkSize`：对限速 CDN 用分段 Range 请求。

对本项目：

- 现有 `OnlineAudioHttpsProxy` 仍然需要，因为 `mpv_audio_kit` 不会替应用做“HTTP 强制升级 HTTPS、拒绝降级重定向”的策略。
- 现有 LX/在线 URL 刷新发生在 `player_provider` 打开曲目之前（`_resolvePlaybackTrack` / `_invalidateLxUrl`），不依赖引擎。`SourceResolver` 不是必需，只有在未来把整个队列交给 mpv 预取时才有价值。
- 现有 `_lxUrlCache` 的 TTL 逻辑仍应留在 `player_provider`，不要下沉到引擎。

### 2.5 音效 / 均衡器

- `setAudioEffects([...])` 支持 86 个 FFmpeg filter，包括 `equalizer`、`superequalizer`、`firequalizer`、`bass`、`treble`、`loudnorm`、`acompressor`、`alimiter` 等。
- EQ 可以固定频段（例如 5 段/10 段/31 段），不再依赖 Android 设备的系统 EQ。
- `ReplayGain` 支持 track/album 模式、preamp、fallback。
- `setGapless` / `setPrefetchPlaylist` 支持无缝与预取。

对本项目：

- **收益**：可以把 Android 系统 5 段 EQ 换成跨平台固定频段 EQ，未来做 10/31 段也顺理成章；桌面也能有 EQ。
- **成本**：现有设置页按“后端返回的频段”渲染并持久化增益索引；换频段集合会导致旧设置错位，需要迁移策略（按频率映射或重置）。
- **注意**：`mpv_audio_kit` 的 EQ 是播放链路上的 FFmpeg filter，和系统 EQ 的听感/增益范围不同，需要重新校准 UI 的 dB 范围。

### 2.6 输出 / 设备 / 参数

- `setAudioDriver`：Android 可选 `audiotrack` / `aaudio` / `opensles`，Linux 可选 `pipewire` / `pulse` / `alsa`。
- `setAudioDevice` / `Device.auto`：设备枚举与切换。
- `setAudioExclusive`：Windows/macOS/Linux 独占模式；Android 仅在 aaudio 低延迟模式有意义。
- `setAudioSampleRate` / `setAudioFormat` / `setAudioChannels` / `setAudioSpdif`：输出格式与直通。
- `audioParams` / `audioOutParams` / `audioBitrate` / `currentAo`：与现有桌面面板需要的字段基本对齐。

移动端当前把这些流全部返回空、`setAudioDevice` 空实现；换 mpv 后会“顺带”获得这些能力，但移动端 UI 并没有设备切换面板，属于能力冗余而不是需求。

### 2.7 队列 / 无缝

`mpv_audio_kit` 自带 playlist：`openAll`、`add`、`insert`、`next`、`previous`、`setLoop`、`setShuffle`、`setGapless`、`setPrefetchPlaylist`。

但本项目的队列是**应用级队列**，不是引擎队列：

- 队列项是 `rust.UiTrack`，包含 `source`/`sourceId`/试听标记/统计信息；
- 切歌前要解析在线 URL、必要时走 LX 后备、写统计/scrobble；
- 淡入淡出由 `PlaybackFadeController` 在 Dart 层完成；
- 队列还要持久化到 `library_snapshot.json` / 播放快照。

因此短期内不应把队列下沉到 mpv。若只 `open` 单曲，`setGapless` / `setPrefetchPlaylist` 基本用不上；想用 gapless，需要把“下一首已解析好的 Media”提前塞进 mpv playlist，这会和现有 URL 刷新、统计、淡入淡出耦合，属于独立改造，不是换引擎的附带收益。

### 2.8 平台/构建风险

| 风险 | 说明 |
|---|---|
| 包成熟度 | 0.8.x、单维护者、9 个月、下载量低；核心播放层依赖它需要持续跟进 |
| Android 保活 | 见 §0/§3；这是硬差异 |
| 通知品牌 | 频道名/小图标/封面缩放未暴露，需验证或改插件 |
| iOS 最低版本 | 13.0 → 15.0；需要同步改 Xcode 配置与 CI |
| iOS 后台 | 需要加 `UIBackgroundModes: audio`（当前也没有） |
| Linux glibc | 要求 2.31；需要确认目标发行版/CI 镜像 |
| 构建期网络 | build hooks 首次构建要下载 libmpv；离线 CI 需要预缓存 |
| `hooks`/`code_assets` | 新构建机制，需要确认 Android Gradle/AGP 与 CI 兼容性 |
| 包体 | Android 8.0–8.5MB/ABI，和现有 media_kit libmpv 6MB 左右同量级；不是决定性因素 |

---

## 3. 逐项对照：现有行为能否被覆盖

| 现有行为 | 现有实现 | `mpv_audio_kit` 覆盖 | 结论 |
|---|---|---|---|
| 本地文件播放 | just_audio / media_kit | 支持 `file://`、`content://` | 覆盖 |
| 在线 HTTP(S) + Headers | `PlaybackTrack.headers` | `Media.httpHeaders` | 覆盖 |
| HTTPS-only 代理 | `OnlineAudioHttpsProxy` | 不替代，需要保留 | 保留 |
| LX/在线 URL 刷新 | `player_provider` + `_lxUrlCache` | `SourceResolver` 可选 | 保留现有逻辑 |
| 进度/时长/播放状态 | 两端各自映射 | 完整流 | 覆盖，注意用 `playWhenReady` |
| 完成事件 | `completedStream` | `stream.completed` | 覆盖 |
| 缓冲位置 | `stream.buffer` / `bufferedPositionStream` | `stream.buffer` | 覆盖 |
| 错误 | `stream.error` | `stream.error` | 覆盖 |
| 设备切换 | 仅桌面 | 全平台 | 桌面持平，移动新增 |
| 音频参数/码率 | 仅桌面 | 全平台 | 桌面持平，移动新增；注意 bps |
| 媒体通知（Android） | `audio_service` + 自定义 handler | Media3 session | 覆盖大部分，频道/图标/队列有缺口 |
| 锁屏/通知按钮 | `audio_service` | `MediaSession.actions` | 覆盖 |
| 通知队列 | `queue.add(...)` | 无等价 API | **缺口**（当前未用 Android Auto，但未来要注意） |
| 通知封面 | `trackCoverProvider` → 临时文件 `artUri` | `MediaSessionArtwork.custom(CoverArt(bytes, mime))` | 覆盖，需改接口 |
| 通知点击回 App | `audio_service` 默认 | 需验证 | 需要进一步验证 |
| 蓝牙/耳机按键 | `MediaButtonReceiver` | Media3 session | 需要真机验证 |
| 音频焦点/来电 | `audio_session` | `InterruptionPolicy` | 覆盖，但策略不同 |
| Duck | 自实现 0.2 系数 | 无显式 duck 系数；Android 12+ 系统淡出 | **行为差异**，需验证 |
| 拔耳机暂停 | `becomingNoisyEventStream` | 内置“始终暂停” | 覆盖 |
| Android 前台服务 | `audio_service` | Media3 `MediaSessionService` | 覆盖 |
| 划掉 App 后继续播放 | `audio_service` 缓存引擎 | 文档明确可能销毁引擎 | **硬缺口/回归风险** |
| 暂停 10 分钟后 | `androidStopForegroundOnPause: false` 保留服务 | 暂停 10 分钟后退出前台 | 行为接近，需验证 |
| WakeLock | Manifest 有 `WAKE_LOCK` | 包不自带 wake lock | 需要验证息屏网络卡顿 |
| EQ | Android 系统 5 段 | FFmpeg EQ，任意频段 | 覆盖且更强，需迁移设置 |
| 淡入淡出 | Dart 层 0..1 | 支持 `setVolume(0..100)` | 覆盖，需乘 100，手感变化 |
| Gapless / crossfade | 未实现（TODO） | gapless 支持；crossfade 仍需应用层 | 不是替换的即时收益 |
| 桌面 MPRIS | 有死代码，未接线 | 内置 | 覆盖，但现有代码更便宜 |
| iOS 后台 | 未配置 | 需要 `UIBackgroundModes` | 都要补，不是替换独有 |
| Android Auto | 未使用 | Media3 session 可能暴露当前项，但队列不在 mpv | 未来缺口 |
| 音量刻度 | 0..1 | 0..100 | 映射即可；现有桌面疑似 bug |

### 3.1 真正的“硬缺口”

按影响排序：

1. **Android 划掉 App 后继续播放**：现有 `audio_service` 明确缓存引擎；`mpv_audio_kit` 明确不保证。若产品要求保留该行为，移动端不能直接替换，除非：
   - 保留 `audio_service` 作为会话/前台服务，只把引擎换成 mpv（关闭 mpv session）；或
   - 自己实现 `FlutterEngineCache` + 前台服务保活（等于重做 `audio_service` 的一部分）。
2. **通知品牌与队列**：频道名、小图标、封面缩放、队列列表没有公开配置；需要验证能否通过插件资源覆盖，否则是可见的 UX 回退。
3. **Duck 语义**：现有 0.2 系数是明确的产品行为；mpv 的 `pauseAndResume` 更偏向“暂停/恢复”，Android 12+ 的淡出是系统行为，不可精确控制。
4. **媒体会话元数据接口**：`PlaybackTrack` 目前只有 URI/headers/enforceHttps，没有标题/艺术家/专辑/封面。用 mpv session 必须扩展这个接口，或新增一个 `updateNowPlaying` 方法；桌面 `MediaKitBackend` 需要提供 no-op 实现。这不是大工程，但会打破“后端完全不懂元数据”的现状。

### 3.2 不是缺口的点

- **格式广度**：当前扫描器只收 mp3/flac/m4a/wav，`just_audio` 都支持；在线源也是常见格式。mpv 的 APE/WMA/DSD 能力在“扫描器扩展格式”之前没有用户价值。
- **iOS 统一**：iOS 当前未接入 sidecar，也未配置后台；短期不是重点。等 iOS 真正要发布时再评估，届时 mpv_audio_kit 可能更成熟。
- **桌面 MPRIS**：现有 `linux_mpris.dart` 已实现完整 MPRIS2 对象、属性推送、Seek/Next/Previous 桥接；接线成本远低于换引擎。
- **桌面 EQ**：桌面设置页仍是 `SettingsPlaceholder`，不是当前需求。

---

## 4. 三方案对比

### 方案 A：两端统一替换为 `mpv_audio_kit`

**收益**

- 一套引擎、一套后端实现，删除 `MediaKitBackend` / `JustAudioBackend` / `LaetibeatAudioHandler` / `AudioInterruptionResumeIntent`；
- 桌面获得 MPRIS/SMTC、EQ、设备/参数/码率；
- 移动获得设备/参数/码率、FFmpeg EQ、统一 codec 行为；
- 未来 Windows/macOS/iOS 的接入成本下降；
- 依赖数量减少（去掉 media_kit + 2 个 libs + just_audio + audio_service + audio_session + dbus，换 1 个包）。

**成本/风险**

- 一次性改两端，回归面最大；出问题很难判断是引擎、会话还是平台配置；
- Android 保活/通知品牌/队列三个硬缺口必须先解决；
- iOS 13→15、后台模式、Flutter 版本/构建 hooks；
- 音量刻度、fade 手感、EQ 设置迁移；
- 年轻依赖进入核心路径，升级节奏受单维护者影响；
- 桌面 Linux glibc/构建期下载需要验证。

**适用前提**

- 明确接受“划掉即停”或已经设计好引擎保活；
- 未来 6–12 个月确实要上 iOS/Windows/macOS；
- 愿意承担包成熟度风险并持续跟进。

### 方案 B：只替换移动端

**收益**

- 桌面 `media_kit` 不动，风险局限在 Android/iOS；
- 移动端获得 mpv 格式/EQ/设备信息；
- 为未来两端统一做技术验证。

**成本/风险**

- **承担最高的 Android 保活/通知回归风险**；
- 仍然保留两套引擎封装（`MediaKitBackend` + 新 backend），没有真正简化；
- 需要重写 `LaetibeatAudioHandler` 的等价桥接（元数据、封面、命令、队列）；
- 移除 `audio_service` 后，`MainActivity`、Manifest、通知配置都要改；
- iOS 最低版本与后台配置仍需处理；
- 当前格式/EQ 收益并不紧迫。

**结论**

在不解决保活的前提下，**B 是三个选项里性价比最差的**：付出最高风险，换取的多是未来收益。

### 方案 C：暂不替换

**收益**

- 保留已验证的 Android 后台/通知链路；
- 保留成熟依赖（media_kit / just_audio / audio_service）；
- 不引入新的构建机制与包成熟度风险；
- 把精力放在当前真正的缺口（MPRIS 接线、iOS 后台配置、EQ 频段、播放 bug）。

**成本**

- 继续维护两套后端；
- 桌面没有 MPRIS/EQ（但可单独补）；
- 未来若要统一，仍需一次迁移。

**结论**

在当前产品阶段（Android + Linux，格式限于四种，iOS/Windows 未发布），C 的收益/风险比最好。

### 4.1 决策矩阵

| 维度 | A 两端统一 | B 仅移动端 | C 暂不替换 |
|---|---|---|---|
| 当前用户收益 | 中（桌面 MPRIS/EQ，移动设备信息） | 低-中（移动 EQ/格式，但格式未用） | 低（维持现状） |
| Android 后台风险 | 高 | 高 | 无 |
| 迁移工作量 | 大 | 中 | 无 |
| 依赖风险 | 中-高（年轻包进核心） | 中-高 | 低 |
| 架构简化 | 高 | 低（仍两套） | 无 |
| 未来扩展（iOS/桌面） | 高 | 中 | 低 |
| 与当前产品阶段匹配 | 低 | 低 | **高** |

---

## 5. 推荐与触发条件

### 5.1 推荐

**方案 C：暂不替换。**

具体做法：

1. 保留 `PlaybackBackend` 抽象和两端实现，不做引擎迁移。
2. 先补当前真实缺口：
   - 接线 `linux_mpris.dart`，让桌面有 MPRIS（比换引擎便宜一个数量级）；
   - 给 iOS 补 `UIBackgroundModes`（如果 iOS 要进入开发）；
   - 修桌面音量刻度 / 码率单位（见 §7）；
   - 如果要做 10/31 段 EQ，先在现有 Android 系统 EQ 上评估，或把 EQ 作为独立适配层，不绑定引擎替换。
3. 把 `mpv_audio_kit` 放进技术观察清单，按触发器重新评估。

### 5.2 重新评估的触发器

满足任意两条再启动迁移评估：

- iOS 进入实际发布计划（需要统一引擎/后台/格式）；
- 本地扫描器扩展到 mp3/flac/m4a/wav 之外（APE/WMA/DSD/OGG 等）；
- 产品明确要求 gapless / crossfade / 10 段以上 EQ，且现有引擎无法低成本实现；
- `mpv_audio_kit` 发布 1.0 或连续 6 个月无破坏性升级，下载量/采用率明显上升；
- 包方提供 Android 引擎保活方案，或通知频道/图标可配置；
- 桌面/Windows/macOS 多端发布成为明确目标。

### 5.3 如果一定要换：推荐顺序

**不要两端同时换。** 建议：

#### 阶段 0：技术 spike（1–2 天）

- 在独立分支加 `mpv_audio_kit`，写一个最小 `MpvAudioBackend`，只验证：
  - Android 前台播放、锁屏、通知、蓝牙按键；
  - 划掉 App 后是否继续（预期：不继续）；
  - `setMediaSession(null)` + 保留 `audio_service` 时，后台是否仍稳定；
  - Linux 播放、设备切换、MPRIS；
  - 本地 mp3/flac/m4a/wav 与在线 URL（带 headers/proxy）。
- 不合并，只产出验证结论。

#### 阶段 1：桌面试点（如果 spike 通过）

- 用 `MpvAudioBackend` 替换 `MediaKitBackend`；
- 删除 `media_kit` / `media_kit_libs_linux` / `dbus` / `linux_mpris.dart`（MPRIS 由 mpv session 接管）；
- 验证 Linux glibc、PipeWire/PulseAudio、设备切换、MPRIS、包体、启动时间；
- 保留移动端 `just_audio` 不动。

#### 阶段 2：移动端（必须先解决保活）

两条路线，按优先级：

1. **保留 `audio_service` + `audio_session`，只换引擎**（推荐先试）：
   - `MpvAudioBackend` 创建 `Player`，但 `setMediaSession(null)`；
   - `LaetibeatAudioHandler` 原样保留，继续驱动通知/队列/锁屏；
   - `audio_session` 继续处理焦点/中断/拔耳机；把 `_player.pause()/play()` 换成 backend 方法；
   - 验证：无 mpv session 时，`audio_service` 的前台服务是否足以让 mpv 在后台稳定播放；音频焦点是否仍由 `audio_session` 正确接管。
   - 优点：保活/通知/队列/命令全部复用已验证代码；缺点：仍然依赖 `audio_service`，且两套会话状态需要避免冲突。
2. **使用 mpv 自带 session**（只有在接受重做保活时才选）：
   - 删除 `audio_service` / `audio_session` / `LaetibeatAudioHandler`；
   - 扩展 `PlaybackTrack` 携带元数据/封面，或新增 `updateNowPlaying`；
   - `autoApplyPlaylistNavigation: false`，由 `player_provider` 处理 Next/Previous；
   - 处理通知频道/图标/队列缺口；
   - 解决划掉 App 后的引擎保活（`FlutterEngineCache` + 前台服务，或接受停止）。

### 5.4 移动端保活方案对比

| 方案 | 工作量 | 风险 | 结论 |
|---|---|---|---|
| 保留 `audio_service`，mpv 关闭 session | 低-中 | 中（需验证无 session 后台） | 若必须换引擎，优先 |
| mpv session + 自建引擎保活 | 高（等于重做 audio_service 一部分） | 高 | 不推荐 |
| mpv session + 接受划掉即停 | 低 | 产品行为回退 | 需要产品决策 |

---

## 6. 迁移时必须处理的细节

即使最终决定替换，以下点不能漏：

1. **`playingStream` 用 `playWhenReady`**
   - `stream.playing` 是实际出声状态，seek/buffering 会短暂变 false；`player_provider` 的 `isPlaying`、通知、scrobble 都依赖稳定意图。
2. **`phaseStream` 用 `MpvPlaybackState` 映射**
   - `idle → idle`、`loading → loading`、`buffering → buffering`、`playing/paused → ready`、`completed → completed`；
   - 错误仍由 `errorStream` 驱动，保持现有 `error` 优先级。
3. **`completedStream` 用 `stream.completed`**
   - 不要用 `endFile`：`endFile` 在 stop/error 时也会发，会导致误切歌。
4. **`bufferedPositionStream` 用 `stream.buffer`**
   - 它是“已缓冲到的绝对时间戳”，不是“缓冲深度”；与现有语义一致。
5. **`audioBitrateStream` 除以 1000**
   - mpv 返回 bps；现有 UI 按 kbps 显示。
6. **`setVolume` 乘 100**
   - 上层 0..1；mpv 0..100（100 为 unity）。注意 cubic 曲线会让淡入淡出听感变化，必要时调整 `PlaybackFadeController` 的曲线。
7. **`Media.httpHeaders` 与 proxy 二选一**
   - 与现有逻辑一致：`enforceHttps` 时用 proxy URL，且不再把 headers 传给引擎；否则直接传 headers。
8. **媒体会话命令不要自动执行队列导航**
   - 设 `autoApplyPlaylistNavigation: false`，把 `MediaSessionCommandNext/Previous/SeekTo` 转给 `player_provider`，否则会绕过 LX URL 刷新、统计、淡入淡出。
9. **`PlaybackTrack` 需要元数据**
   - 至少 `title/artist/album/artworkBytes`；封面异步到达时再调用 `setMediaSession(copyWith(artwork: ...))`。
   - 桌面 `MediaKitBackend` 需要 no-op 实现，避免接口污染。
10. **EQ 频段迁移**
    - 旧设置按索引存增益；换频段集合后按频率就近映射，或提供“重置 EQ”提示。
11. **Android 平台清理**
    - `MainActivity` 从 `AudioServiceActivity` 改回 `FlutterActivity`（若移除 audio_service）；
    - Manifest 删除 `AudioService` / `MediaButtonReceiver`（若移除 audio_service）；
    - 通知频道/图标/封面缩放需要重新实现或接受默认。
12. **iOS**
    - `IPHONEOS_DEPLOYMENT_TARGET` 13.0 → 15.0；
    - `Info.plist` 加 `UIBackgroundModes: [audio]`；
    - 确认 Flutter 3.47.4+（当前 3.50.1 满足）。
13. **构建**
    - 首次构建需要网络下载 libmpv；CI 需预缓存或允许网络；
    - 确认 `hooks`/`code_assets` 与 Android Gradle/AGP 版本兼容；
    - Linux 确认 glibc ≥ 2.31 与 ALSA/PipeWire/PulseAudio 运行时依赖。

---

## 7. 独立于替换的现有问题

### 7.1 P0：桌面音量刻度疑似错误

`MediaKitBackend.setVolume`（`playback_backend.dart:237-238`）：

```dart
Future<void> setVolume(double volume) =>
    _player.setVolume(volume.clamp(0.0, 1.0));
```

media_kit 1.2.6 的 `Player.setVolume` 文档明确写 “Defaults to `100.0`”，实现直接把值写入 mpv 的 `volume` 属性（`real.dart:781-790`），该属性范围是 0..100。上层 `PlaybackFadeController` 传入的是 0..1。

**推断**：桌面端最大音量只有 1%，实际听感会非常小；如果用户靠系统音量补偿，可能一直没注意到。

**需要验证**：在 Linux 桌面播放一首歌，确认 `setVolume(1.0)` 的实际响度；如果确认，修复为 `volume.clamp(0.0, 1.0) * 100`，并检查 fade 曲线。

### 7.2 P1：iOS 后台播放未配置

`ios/Runner/Info.plist` 没有：

```xml
<key>UIBackgroundModes</key>
<array>
  <string>audio</string>
</array>
```

当前 `just_audio` 在 iOS 上也无法后台播放；这不是替换引入的问题，但会在 iOS 开发时暴露。

### 7.3 P1：MPRIS 死代码

`lib/widgets/integration/linux_mpris.dart`（462 行）实现了完整的 MPRIS2 根对象/Player 接口、属性推送、Seek/Next/Previous 桥接，但 `mediaSessionServiceProvider` 始终返回 `NoopMediaSessionService`，`bootstrap.dart` 没有接线。桌面因此没有媒体控制。

**建议**：单独接一个 `LinuxMprisMediaSessionService`，在 `bootstrap` 中按平台注入；这比换引擎便宜得多。

### 7.4 P2：码率单位

`PlaybackBackend.audioBitrateStream` 注释写 “Kbps”，`device_panel.dart:91-93` 按 `kbps` 显示；media_kit 的 `audio-bitrate` 与 mpv_audio_kit 的 `audioBitrate` 都是 bps。

**需要验证**：桌面播放时看码率显示是否大了 1000 倍；如果确认，在 backend 或 UI 统一除以 1000。

### 7.5 P2：桌面无 EQ / 后端能力不对称

`MediaKitBackend` 未实现 `AudioEffectsController`；移动端有系统 EQ。桌面设置页仍是占位，所以当前不是用户可见问题，但两端能力已经不对称。若未来桌面要 EQ，media_kit 没有直接的 FFmpeg filter API，可能需要走 mpv 原始属性或换引擎。

### 7.6 P2：`MediaKitBackend.phaseStream` 只有两态

`buffering ? buffering : ready`，没有 `idle/loading/completed/error`。目前 `player_provider` 靠完成事件和错误流补足，但通知/UI 在“刚打开、尚未起播”时可能短暂显示 `ready`。这不是阻塞问题，但说明两端 `phase` 语义并不完全一致；换引擎时反而可以借 `MpvPlaybackState` 统一。

---

## 8. 需要进一步验证的清单

以下结论不能仅靠静态代码确认，落地前必须实测：

### Android

- [ ] 划掉 App 后，`mpv_audio_kit` 是否继续播放（预期：不继续；需确认是否可通过 `FlutterEngineCache` 保留）。
- [ ] 保留 `audio_service` + `setMediaSession(null)` 时，mpv 在后台/锁屏/息屏是否稳定。
- [ ] 媒体通知的频道名、小图标、封面缩放能否自定义；默认样式是否可接受。
- [ ] 通知点击是否回到 App/播放页。
- [ ] 蓝牙/有线耳机按键、Android Auto（若未来需要）。
- [ ] 来电/其他 App 播放时：暂停/恢复、duck、拔耳机行为。
- [ ] 暂停 10 分钟后前台服务退出、通知保留、再次播放是否正常。
- [ ] 息屏 + 网络卡顿是否因无 wake lock 而停摆。
- [ ] EQ 频段与旧设置迁移后的听感/增益范围。

### iOS

- [ ] `UIBackgroundModes` + iOS 15 最低版本后的后台/锁屏/Control Center。
- [ ] `AVAudioSession` 分类/中断行为是否与现有 `audio_session` 配置一致。
- [ ] 本地 mp3/flac/m4a/wav 与在线流的播放/seek。

### Linux

- [ ] `mpv_audio_kit` 在目标发行版/CI 的 glibc、ALSA/PipeWire/PulseAudio 运行时。
- [ ] MPRIS 的 bus name、metadata、Seek/Next/Previous 是否与现有 `linux_mpris.dart` 等价。
- [ ] 设备切换、采样率/位深显示、独占模式。
- [ ] 构建期下载 libmpv 在离线/CI 环境的行为。

### 通用

- [ ] 桌面 `setVolume(1.0)` 的实际响度（验证 §7.1）。
- [ ] 码率显示单位（验证 §7.4）。
- [ ] `httpHeaders` + `OnlineAudioHttpsProxy` 组合下 Range/重定向是否正常。
- [ ] 长队列（1 万首）下媒体会话/内存/CPU。
- [ ] 包升级策略：0.x 破坏性变更频率、issue 响应、许可证合规（libmpv LGPL 可替换性）。

---

## 9. 附录

### 9.1 关键文件

| 文件 | 作用 |
|---|---|
| `laetibeat_flutter/lib/widgets/player/playback_backend.dart` | `PlaybackBackend` 接口 + `MediaKitBackend` |
| `laetibeat_flutter/lib/core/playback/just_audio_backend.dart` | 移动端 just_audio 实现、audio_session、Android EQ |
| `laetibeat_flutter/lib/core/playback/laetibeat_audio_handler.dart` | Android 媒体通知/锁屏/队列桥接 |
| `laetibeat_flutter/lib/core/playback/audio_interruption_resume_intent.dart` | 中断后是否恢复的意图状态机 |
| `laetibeat_flutter/lib/core/playback/audio_effects.dart` | EQ 抽象接口 |
| `laetibeat_flutter/lib/core/playback/online_audio_https_proxy.dart` | HTTPS-only 代理、Range/headers/重定向 |
| `laetibeat_flutter/lib/core/playback/playback_fade_controller.dart` | 淡入淡出 |
| `laetibeat_flutter/lib/widgets/player/player_provider.dart` | 队列、URL 解析、LX 后备、统计、fade 编排 |
| `laetibeat_flutter/lib/app/bootstrap.dart` | 全平台注入 `MpvAudioBackend`、初始化 `AudioService` 与 `AudioFocusService` |
| `laetibeat_flutter/lib/core/playback/audio_focus_service.dart` | `audio_session` 焦点 / 打断 / duck / 耳机拔出 |
| `laetibeat_flutter/lib/core/playback/laetibeat_audio_handler.dart` | `audio_service` 媒体会话桥接（Android 通知、Linux MPRIS） |
| `laetibeat_flutter/android/app/src/main/AndroidManifest.xml` | 前台服务/媒体按钮/权限 |
| `laetibeat_flutter/android/app/src/main/kotlin/com/otimeum/laetibeat/MainActivity.kt` | `AudioServiceActivity` + 通知权限 |
| `laetibeat_core/src/scanner.rs` | 本地扫描支持的扩展名（mp3/flac/m4a/wav） |

### 9.2 `mpv_audio_kit` 关键 API 速查

```dart
MpvAudioKit.ensureInitialized();

final player = Player();
await player.setMediaSession(const MediaSession(
  actions: {MediaAction.playPause, MediaAction.next, MediaAction.previous, MediaAction.seek},
  autoApplyPlaylistNavigation: false,
));

await player.open(Media(
  url,
  httpHeaders: headers,
  extras: {'title': title, 'artist': artist, 'album': album},
), play: true);

player.stream.playWhenReady.listen(...);   // 播放/暂停意图
player.stream.playbackState.listen(...);    // idle/loading/buffering/playing/paused/completed
player.stream.buffer.listen(...);           // 已缓冲到的绝对位置
player.stream.audioBitrate.listen(...);     // bps
player.stream.mediaSessionCommands.listen(...);

await player.setVolume(80);                 // 0..100
await player.setAudioEffects([...]);        // FFmpeg EQ/DSP
```

### 9.3 结论一句话（历史）

**现在换，收益是“未来跨平台”，代价是“把已验证的 Android 后台/通知链路重做一遍”，不划算；先补 MPRIS、iOS 后台、音量/码率这些真实缺口，等触发条件出现再迁移。**

> 2026-12-14 更新：迁移已完成。实际结果表明该风险可控——保留 `audio_service` 独占媒体会话并移除 mpv 自带的 `MpvMediaSessionService` 后，Android 划掉 App 后仍可后台播放并自动切歌。
