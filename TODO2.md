# TODO2：共享核心迁移与多端路线

> 创建：2026-12-12
> 基线：`main` @ `v1.5.3`；迁移在 Unreleased 进行，暂不发布新版本。
> 原则：**行为以 `laetibeat` 原项目为准**；`laetibeat-server` 仅作参考，已冻结，不再作为产品后端。
> 目标：把 Flutter 侧的音源选择、fallback、搜索聚合、sidecar 等业务编排逐步上移到 Rust 共享层，供 Flutter / Kotlin / GTK / Qt 复用。

## 0. 当前状态

### 已完成

- 新增 `laetibeat_domain`：
  - `TrackRef` / `encode_pair` / `decode_pair`
  - `SourceError` / `ErrorCode`
  - `SourceKind` / `TrackMetadata`
  - `MusicSource` trait
  - `PlaybackPlan` / `PlaybackOrigin` / `ResolvedAudio` / `ResolutionStep`
- 新增 `laetibeat_service`：
  - `SourceRegistry`
  - `PlaybackService::resolve`
  - `lx_quality_ladder` / `online_fallback_quality_ladder`
- 新增 13 个单元测试，锁定原 Flutter fallback 行为。
- 文档更新：`CHANGELOG.md`、`ARCHITECTURE.md`、`TODO.md`、`PLAN.md`。

### 当前分工

| 能力 | 现在位置 |
|---|---|
| 本地库 / 扫描 / SQLite / 统计 | Rust `laetibeat_core` |
| OpenSubsonic 客户端 | Rust `laetibeat_remote` |
| 网易云 / QQ host 客户端 | Rust `laetibeat_online` |
| LX 运行时 / 脚本 | Rust `laetibeat_lx` |
| 播放源选择、试听判断、LX fallback | Dart `player_provider.dart` |
| 在线音频 HTTPS 代理 | Dart `online_audio_https_proxy.dart` |
| sidecar 生命周期 | Dart `mode_host.dart` |
| 搜索聚合 | Dart 页面 / Provider |
| 收藏持久化 | Dart `SharedPreferences` + Provider |
| 队列 / 播放引擎 / 媒体会话 | Flutter / 平台层（保留） |

### 关键结论

- 功能完整 ≠ 解耦彻底。原项目目前是“Flutter 应用 + Rust 数据/适配层”，不是“Rust 核心 + 多端 UI”。
- 音频引擎、UI、平台服务留在客户端是正确的。
- 需要上移的是：**源选择、搜索聚合、播放策略、fallback、sidecar、收藏/歌单/统计**。
- 迁移按垂直切片推进，每一步保持 Flutter 可回退。

## 1. P0：播放解析迁移

### 1.1 实现 `MusicSource` 适配器

- [ ] `LocalSource`：包装 `laetibeat_core` 本地库，`path` / `content://` 作为 native id。
- [ ] `OpenSubsonicSource`：包装 `laetibeat_remote::subsonicStreamUrl`。
- [ ] `NeteaseSource`：包装 `laetibeat_online::OnlineClient`，映射 `OnlineError::Unauthorized` → `ErrorCode::SourceAuthRequired`。
- [ ] `QqSource`：同上，`lx_platform = "tx"`。
- [ ] `LxSource`：包装现有 `LxSourceManager` / `resolveLxMusicUrl`，实现 `resolve_fallback`。
- [ ] `OnlineSource` 需要 `lx_fallback_enabled`，并区分 native / preview / fallback 的 `origin` 与 `scrobble_eligible`。

### 1.2 FRB 入口

- [ ] 在 `laetibeat_flutter/rust/src/api/` 新增 `resolve_playback`：
  - 输入：`UiTrack`、quality、LX 后备开关、metadata。
  - 输出：`UiPlaybackPlan`（url、headers、origin、is_preview、scrobble_eligible、enforce_https、trace）。
- [ ] 保持旧 FRB API 不变，避免影响现有 Flutter 页面。

### 1.3 Flutter 并行验证

- [ ] 新增设置或调试开关：

```text
rustPlaybackResolver = off | shadow | on
```

- [ ] `off`：完全走现有 Dart `_resolveTrack`。
- [ ] `shadow`：两边都算，Rust 只记录 plan，不参与播放；对比 url / origin / preview / headers。
- [ ] `on`：Rust 解析，Dart 只负责播放。
- [ ] 先在本机日志中输出差异，再决定是否切换默认值。

### 1.4 删除 Dart fallback

- [ ] `player_provider.dart` 的 `_resolveTrack` 改为调用 `resolvePlayback`。
- [ ] 删除 Dart 侧：
  - 在线/LX 分支选择
  - 试听后 LX fallback
  - LX 音质阶梯
  - `_resolveOnlineLxFallback`
- [ ] 保留 Dart 侧：
  - 队列 / 播放状态
  - 音频引擎
  - 媒体会话
  - UI 错误展示

### 验收标准

- [ ] 本地、Subsonic、网易云普通/VIP、QQ、LX 全部可播放。
- [ ] 网易云未登录 VIP：关闭后备返回试听；开启后备走 LX 或报错。
- [ ] 登录错误不触发 LX。
- [ ] 音质顺序固定为 preferred → 可用档位 → 128k。
- [ ] QQ LX fallback 的 origin 为 `lx_fallback`。
- [ ] `shadow` 下无行为差异，或差异均有记录和测试。

## 2. P1：搜索聚合

- [ ] 在 `laetibeat_service` 增加 `search_all`：
  - 本地 / Subsonic / 在线 / LX 统一 fan-out。
  - 统一 `SearchResult` 分组。
  - 支持 source 过滤、limit/offset、partial 状态。
- [ ] 统一错误策略：单源失败不拖垮整体，返回 partial。
- [ ] FRB 暴露 `searchAll`。
- [ ] Flutter 搜索页改为调用共享层，删除页面内 fan-out。
- [ ] 验收：搜索页各分类数量、分页、平台切换与现有行为一致。

## 3. P1：Sidecar 生命周期

- [ ] 把 host 启动/停止/健康检查/重启收敛到 Rust 或共享 helper：
  - 随机 loopback 端口
  - 随机 token
  - `LAETIBEAT_MUSICAPI_LISTEN` 解析
  - 数据目录
  - parent PID watchdog
  - 启动超时与错误信息
- [ ] Flutter 仍保留平台相关部分：
  - 可执行文件路径
  - Android `nativeLibraryDir`
  - 权限/进程限制
- [ ] Kotlin / GTK / Qt 后续复用同一 helper。
- [ ] 验收：模式切换、进程崩溃重启、父进程退出清理与现有行为一致。

## 4. P1：HTTPS 代理与 URL 缓存

- [ ] 把在线 URL 策略收敛到共享层：
  - HTTP → HTTPS
  - 拒绝 HTTPS → HTTP
  - 最大重定向次数
  - Range / If-Range 转发
- [ ] 共享 LX URL 缓存：
  - TTL
  - 失败失效
  - 按 source/native/quality 建 key
- [ ] 客户端只消费 `PlaybackPlan`，不自己判断 URL 是否安全。
- [ ] 验收：Range 拖动、过期 URL 刷新、HTTPS 强制跳转与现有行为一致。

## 5. P2：收藏 / 歌单 / 统计

- [ ] 统一收藏接口：
  - 本地 / Subsonic / 网易云
  - 收藏状态读写
  - 失效与撤销
- [ ] 统一歌单接口：
  - 本地 / Subsonic / 网易云
  - 创建、收藏、加歌、删歌
- [ ] 统计仍以本机 `play_events` 为准；共享层负责写入来源、origin、试听排除规则。
- [ ] 验收：收藏状态跨页面同步、歌单写入失败回滚、听歌足迹口径不变。

## 6. P2：多端绑定

- [ ] 新增 `laetibeat_sdk` 薄门面（可选，等第二个客户端接入时再做）。
- [ ] Flutter 继续使用 FRB。
- [ ] Kotlin / GTK / Qt 使用 UniFFI 或 C ABI：
  - 先做只读 API：sources / search / resolve_playback
  - 再做写操作：favorites / playlists / scrobble
- [ ] 不在 UI 层重复实现音源逻辑。
- [ ] 验收：第二个客户端能完成“搜索 → 播放解析 → 播放”闭环。

## 7. 测试与回归

### 单元测试

- [ ] 各 adapter 的错误映射。
- [ ] 音质阶梯。
- [ ] fallback 策略。
- [ ] URL 策略 / 缓存过期。
- [ ] 搜索 partial 合并。

### 集成 / 真机

- [ ] 本地文件。
- [ ] OpenSubsonic / Navidrome。
- [ ] 网易云普通曲目。
- [ ] 网易云未登录 VIP / 试听。
- [ ] 网易云登录后 VIP。
- [ ] QQ 普通 / VIP。
- [ ] LX 可用 / 脚本缺失 / 平台不可用。
- [ ] 播放失败重试与自动下一首。
- [ ] Range 拖动和长时间播放。

## 8. 已知问题 / 技术债

- [ ] Dart 侧仍使用 `Set` 音质阶梯；Rust 共享层已修复，切换后删除旧实现。
- [ ] Dart 侧仍靠 `需要登录` 字符串判断；切换后删除。
- [ ] QQ LX fallback 在 Dart 侧 origin 仍为 null；切换后统一。
- [ ] URL 缓存和 HTTPS 代理仍在 Dart。
- [ ] 搜索 fan-out 仍在页面/Provider。
- [ ] sidecar 生命周期仍在 `ModeHostController`。
- [ ] Subsonic 重连重试是 ad hoc，待收敛为 retry policy。
- [ ] iOS 尚未接入 sidecar。
- [ ] QQ 在线收藏、首页 feed、最近播放尚未接入。
- [ ] OpenSubsonic 封面代理仍需要 Bearer，后续改短期签名 URL。

## 9. 非目标

- 不恢复 `laetibeat-server` 作为独立后端。
- 不把音频引擎、UI、平台通知搬进 Rust。
- 不一次性重写所有 Dart 逻辑。
- 不在迁移中静默改变用户可见行为；差异必须有测试和记录。

## 10. 下一步

1. 实现 `OnlineSource`（网易云/QQ）与 `LxFallbackSource` adapter。
2. 在 `rust_lib_laetibeat` 增加 `resolvePlayback`。
3. Flutter 加 `off / shadow / on` 开关，先跑 `shadow`。
4. 用真实音源回归并对比 plan。
5. 切换 `on`，删除 Dart `_resolveTrack` 中的旧 fallback。
6. 进入搜索聚合迁移。

## 开发约定

- 行为以原项目为准，`laetibeat-server` 只借类型/架构。
- 每次完成改动后自动提交并推送。
- commit 使用中文，例如：

```text
feat: 抽取共享播放解析层
fix: 修复登录错误触发 LX 后备
docs: 更新共享核心迁移计划
```
