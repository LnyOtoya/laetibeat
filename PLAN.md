# Laetibeat 多音源计划

> 状态（2026-12-19）：`native` 已通过 PR #1 合入 `main`；`refactor/pages-features-layout` 已通过 PR #8 合入 `main`；`feature/equalizer-10-band-presets` 已通过 PR #9 合入 `main`；当前稳定版本 `v1.5.3`。当前在 `main` 上完成播放页视觉、暗色模式、移动端 MiniPlayer 交互修复与在线/洛雪音质统一；下载功能完成方案评估后暂缓。共享核心迁移评估后暂缓：当前只做 Flutter，原型保留在 `feature/shared-core` 分支。在线音源使用 QQMusicApi-rs + ncm-api-rs 的 Rust 原生 sidecar；`gomusic` 分支保留 go-music-api 实现作为回退。
> 最后更新：2026-12-19
> 关联文档：`docs/native-modes-migration.md`（native 设计）、`docs/release-checklist.md`（发版）、`TODO.md`（工程债）、`THIRD_PARTY_NOTICES.md`（许可）
>
> 2026-12-19：`feature/equalizer-10-band-presets` 完成十段均衡器与预设、MSEB 风格调音（与 EQ 互斥）、响度归一（ReplayGain 按曲目/专辑 + 动态 loudnorm）、低音增强、声场效果（立体声扩展 / 空间氛围 / 环绕声互斥）、压缩器与限幅器、无缝播放（mpv gapless + 预取）、FFmpeg afade 淡入淡出（最大 5 秒），以及网络波动 / 洛雪后备 / sidecar 启动容错；设置页位于 Expressive 移动端与桌面端“播放与音效”。USB DAC 独占输出本阶段暂缓评估与实现（平台限制见 `ARCHITECTURE.md`）。同日 `main` 继续修复移动端 MiniPlayer 上拉卡死、播放页 Accent Canvas 容器对比度与底部大圆角容器，以及暗色模式播放页背景和传输按钮适配；并统一在线/洛雪音质：洛雪后备继承在线默认音质并映射 `128k / 320k / flac / flac24bit` 阶梯，洛雪默认音质新增 `flac24bit`。下载功能完成网易云下载接口、洛雪后备和存储方案评估后暂缓实现。
>
> 2026-12-12：评估共享核心 / 跨平台 SDK 抽取；因当前只做 Flutter，决定暂缓，不引入未使用的 Rust SDK 层；原型保留在 `feature/shared-core` 分支。
> 2026-12-06：`feature/local-listen-footprint` 将网易云听歌足迹的本周 / 本月改为本机 `play_events` 统计：包含洛雪后备、排除试听，年度继续使用官方报告；新增封面、点击播放、高饱和柱状图取色、统一日期范围和本地午夜自动跨周期。
>
> 2026-12-04：`feature/m3e-shell-miniplayer` 完成 Phase 1 移动端导航与 MiniPlayer：底栏改为 `M3ENavigationBar`，一级目的地统一为首页 / 搜索 / 媒体库；搜索改为 Shell 目的地；MiniPlayer 改为 80dp 播放器 shelf。Phase 2 已实现 top-anchored 整页上移、MiniPlayer 作为页面头部、sheet 底边快速覆盖导航栏、M3E spatial spring + 圆角 morph；队列第三 detent、队列编辑与滑动/拖动排序已实现，横向切歌确认不做。

## 2026-11-27 方向调整：native 分支

旧方案（go-music-api）完整保留在 `gomusic` 分支，不再作为新功能主线。

当前方案（已实现）：

| 模式 | 后端 | 形态 |
|---|---|---|
| 本地 | 现有本地库 | 进程内 Rust |
| Subsonic | `laetibeat_remote` | 进程内 Rust |
| QQ 音乐 | `QQMusicApi-rs` | Rust sidecar |
| 网易云音乐 | `ncm-api-rs` | Rust sidecar |

- 不依赖 Docker / NAS / Node / Python
- 每个模式独立启动/停止
- 切换模式停止旧 sidecar，但保留 Cookie / Credential
- 切回时重新读取凭证并启动

详细设计、阶段与验收见 `docs/native-modes-migration.md`。

2026-12-03 现状：

- `native` 已于 2026-11-27 通过 PR #1 合入 `main`。
- `v1.1.0` 起正式使用两个 Rust sidecar；`v1.2.0`、`v1.3.0`、`v1.4.0`、`v1.4.1` 已陆续发布。
- 1.4.0 新增网易云歌曲 / 歌单 / 专辑收藏与 OpenSubsonic 歌曲收藏；1.4.1 更新 Android 自适应图标。
- 在线首页重设计：已合并到 `main` @ `7ee56a1`（未创建 tag），分支 `feature/online-home-redesign` 保留；固定为今日推荐 / 推荐歌单 / 私人 FM / 雷达歌单 / 为你推荐 / 个性化推荐 / 排行榜七段。
- `gomusic` 冻结保留，旧 tag 不移动。

> 下文为 `gomusic` 分支的历史计划，保留作为回退参考。

## gomusic 历史目标

1. 用 **go-music-api + music-lib** 替代旧网易云 Node API，作为网易云 / QQ 的统一在线音源后端。
2. host 内置在 App 中（Android / Linux），不要求 NAS、Docker 或额外服务。
3. 远程 host 作为可选模式；远程必须 HTTPS + Bearer token。
4. 在线音源统一抽象：搜索、歌单、专辑、榜单、热门、直链、歌词、音质、扫码登录。
5. 洛雪只作为无版权/试听失败时的后备解析，不改变曲目身份。
6. 本地音乐、OpenSubsonic、LX 音源保持独立，不受在线音源影响。

## gomusic 历史架构

```text
Flutter (mobile/desktop)
  └─ Riverpod providers
      └─ Rust `laetibeat_online`
          └─ loopback HTTP + Bearer token
              └─ 内置 / 远程 `laetibeat_musicapi_host`
                  ├─ go-music-api router/service
                  └─ music-lib providers (netease / qq)
```

- 内置模式：App 启动后拉起 Go host，随机 loopback 端口 + 随机 Token；host 生命周期由 App 管理。
- 远程模式：用户填写 HTTPS Base URL + Token；Rust 客户端执行 HTTPS-only/重定向策略。
- 音频：播放器只消费 URL；在线 URL 经本机 HTTPS-only 转发器，HTTP 源升级 HTTPS，拒绝 HTTPS→HTTP 降级。
- 登录：网易云 / QQ / 微信扫码，Cookie 由 host 写入数据目录 `cookies.json`；App 只读取“是否登录”，不接触 Cookie 明文。
- 曲目身份：`source` = `netease` / `qq`；`ui_id` = `source:platformId`；LX fallback 不改变身份。

## 已完成里程碑

### M0：Go host 骨架

- [x] `laetibeat_musicapi_host/` Go module
- [x] loopback 随机端口、Bearer token、数据目录
- [x] 路由屏蔽：封面代理、Cookie 明文接口、Swagger、旧 `/music/*`
- [x] 请求体上限、CORS 移除、脱敏访问日志
- [x] Linux 构建、健康检查、单元测试

### M1：Rust 客户端 + 核心在线

- [x] `laetibeat_online`：HTTPS 策略、搜索/歌单/专辑/榜单/热门/直链/歌词/音质
- [x] FRB API 与 Dart providers
- [x] 设置页：服务地址、Token、测试连接、默认音质、LX 后备
- [x] 搜索页：网易云 / QQ 歌曲、歌单、专辑
- [x] 播放：在线直链、headers、HTTPS-only 转发器、LX fallback
- [x] 网易云搜索修复：music-lib 本地单函数 fork（weapi）

### M2：发现页平台选择

- [x] AppBar 平台切换（网易云 / QQ），选择持久化
- [x] 推荐歌单、排行榜、热门歌曲
- [x] 榜单详情页、分 section 加载/错误/空态、下拉刷新

### M3：登录与我的歌单

- [x] 网易云 QR、QQ QR、微信 QR
- [x] host `cookies.json` 持久化
- [x] `GET /laetibeat/system/platforms` 只返回 `has_cookie`
- [x] `DELETE /laetibeat/system/platforms/{source}` 退出登录
- [x] 设置页账号区、发现页「我的歌单」

### M4：内置打包与进程管理

- [x] Android：Gradle + NDK clang/CGO，arm64 / armv7 / x86_64 host 到 `jniLibs`
- [x] `extractNativeLibs=true` + `useLegacyPackaging=true`
- [x] Linux：CMake 构建并安装 host 到 `bundle/lib`
- [x] Dart `OnlineHostController`：随机端口/token、健康检查、异常重启、父进程退出清理
- [x] 内置 / 远程模式切换与运行时地址覆盖
- [x] Android 真机：DNS、搜索、发现页、播放、后台、kill 重启、force-stop 清理
- [x] Linux bundle host 启动与健康检查

## 目录

```text
laetibeat_online/              Rust 在线音源客户端（MIT）
laetibeat_musicapi_host/       Go host（AGPL-3.0）
  third_party/music-lib/       本地 pinned 副本 + 网易云搜索补丁
laetibeat_flutter/
  lib/widgets/settings/online_*.dart
  lib/pages/mobile/discover/
  lib/pages/mobile/library/online/
  lib/pages/mobile/settings/online/
  lib/core/playback/online_audio_https_proxy.dart
```

## 安全模型

- 远程地址强制 HTTPS；仅 loopback 允许 HTTP。
- 重定向最多 5 跳；远程不跨 host、不允许 HTTPS→HTTP。
- host 默认只绑定 `127.0.0.1`；非 loopback 无 token 拒绝启动。
- 屏蔽 `/api/v1/music/cover`、`/api/v1/system/cookies`、`/music/*`、Swagger。
- 访问日志只记录 method/path/status/duration，不记录 query。
- 内置 Token 每次启动随机生成，不持久化；远程 Token 存 `flutter_secure_storage`。
- Cookie 只存在 host 数据目录；App 侧不返回 Cookie 明文。

## 当前限制

- 扫码登录需要用户在设备上人工确认；自动化只覆盖二维码会话创建/轮询。
- QQ 部分 VIP/版权歌曲直链返回 500；可开启洛雪后备或登录 QQ。
- QQ 在线收藏、QQ 首页 feed、QQ 在线媒体库与最近播放尚未接入。
- 在线 sidecar 仅 Android / Linux 内置；iOS 尚未接入。
- 桌面端在线音乐入口尚未补齐（Linux host 打包已就绪）。
- `gomusic` 分支的远程 host 是单用户假设；多用户共享会串 Cookie。该限制不适用于 `main` 的内置 sidecar。
- `third_party/music-lib` 只存在于 `gomusic` 分支；上游修复网易云搜索后应删除并 bump 版本。

## M5：清理与合规

- [x] Gradle 支持 arm64 / armv7 / x86_64 host
- [x] CI host 矩阵：Linux amd64/arm64 + Android arm64/armv7/x86_64
- [x] `THIRD_PARTY_NOTICES.md` 增加 go-music-api / music-lib / qr_flutter
- [x] 关于页增加 AGPL 源码入口与 LicenseRegistry 条目
- [x] `TODO.md` 顶部更新当前状态并标注历史条目
- [x] `ARCHITECTURE.md` 与实现同步
- [x] 发版预检脚本 `scripts/release_preflight.sh` 与 `docs/release-checklist.md`
- [x] 首次 CI / Release 验证（v1.0.0–v1.4.1 均成功）

## 历史

旧网易云 Node API 实现保留在 `api` 分支，不再维护。`main` 已移除
`laetibeat_netease`、旧网易云 UI/缓存/HTTPS 代理与 Node API 后端。

## 验收

当前 `main`：

- `flutter analyze`：0 error
- `flutter test`：通过
- `cargo test --workspace`：通过
- `scripts/release_preflight.sh vX.Y.Z --build`：通过
- Android 真机 + Linux bundle：内置 host 可用

`gomusic` 历史分支另行运行 `go test ./...`；该检查不适用于 `main`。
