# Laetibeat 后端现状评估与演进建议

> 评估日期：2026-12-10
> 评估范围：`laetibeat_core`、`laetibeat_remote`、`laetibeat_online`、`laetibeat_lx`、`laetibeat_qq_host`、`laetibeat_netease_host`、`laetibeat_flutter/rust` 及 Flutter 侧关键调用点
> 评估方式：仅阅读代码与文档，未修改任何文件。文中凡不能从代码直接确认的结论，均标注「需要进一步验证」。

---

## 0. 结论摘要

1. **当前后端不是“独立音乐服务”，而是“Flutter 应用 + Rust 业务库 + 两个外部 sidecar 进程”的混合体。** 真正的业务编排大量落在 Dart 侧，Rust 侧更像“能力提供者”。
2. **可复用性排序：`laetibeat_lx` > `laetibeat_online` ≈ `laetibeat_remote` > `laetibeat_core` 的存储层 > 统一模型层。**
3. **最大的结构性障碍不是“代码质量”，而是三处断层**：
   - 业务编排在 Dart（`player_provider.dart`、`online_provider.dart` 直接发 HTTP）；
   - 数据模型至少五套并存（`Track` / `UiTrack` / `OnlineTrack` / `RemoteTrack` / LX 模型）；
   - 存储是进程级 `OnceLock<Mutex<Connection>>` 单例 + 一个 Dart JSON 快照，没有统一仓储层。
4. **推荐方案 B（保留有效模块、重整核心架构）**，但落点不是“在原 crate 上继续加抽象”，而是：
   - 新建一个纯 Rust 的 `laetibeat_service`（或 `laetibeat_domain` + `laetibeat_server`），
   - 以 `laetibeat_lx`、`laetibeat_online`、`laetibeat_remote` 作为适配器输入，
   - 把 Flutter 降级为“HTTP/FRB 客户端之一”。
5. **不建议直接选 A**：现有 crate 边界与 FRB 形态会把“服务化”拖回“桌面应用内部库”。
   **也不建议选 C**：`laetibeat_lx` 的 QuickJS 宿主、多平台搜索/歌单解析，以及 `laetibeat_remote` 的 OpenSubsonic 客户端，都是已经踩过坑的可靠代码，重写成本高且收益低。

---

## 1. 现状架构

### 1.1 物理形态

工作区成员（根 `Cargo.toml`）：

| crate | 形态 | 说明 |
|---|---|---|
| `laetibeat_core` | 库 | 本地扫描、模型、SQLite 存储（Subsonic 缓存库 / 歌单 / 统计） |
| `laetibeat_remote` | 库 | OpenSubsonic **客户端** + LRCLIB/LiriQo 歌词 |
| `laetibeat_online` | 库 | QQ/网易云 sidecar 的 **无状态 HTTP 客户端** |
| `laetibeat_lx` | 库 | 洛雪自定义源宿主（QuickJS）+ 内置多平台搜索/歌单 |
| `laetibeat_flutter/rust` | cdylib | FRB 门面（`rust_lib_laetibeat`） |
| `laetibeat_qq_host` | 二进制 | QQ 音乐 sidecar（axum） |
| `laetibeat_netease_host` | 二进制 | 网易云 sidecar（axum，4600+ 行） |

运行拓扑：

```text
Flutter (Dart)
 ├─ 直接 HTTP ──────────────► laetibeat_qq_host / laetibeat_netease_host
 ├─ FRB ─► rust_lib_laetibeat ─► laetibeat_core / remote / online / lx
 └─ MethodChannel 启动/停止 sidecar（mode_host.dart）
```

sidecar 由 Flutter 通过 `MethodChannel` 启动（`lib/widgets/settings/mode_host.dart`），监听 loopback、Bearer token、父进程 watchdog。也就是说：**“服务”目前是客户端的子进程，生命周期由 UI 控制。**

### 1.2 四种音源的接入方式

| 音源 | 接入方式 | 代码位置 |
|---|---|---|
| 本地 | Rust 直接扫盘，返回内存 `MusicLibrary`；快照由 Dart 写 JSON | `laetibeat_core/src/scanner.rs`、`lib/widgets/settings/persistence.dart:214` |
| OpenSubsonic | 进程内客户端，全局注册表保存 `Client` | `laetibeat_remote/src/lib.rs:17-18` |
| QQ / 网易云 | 独立 sidecar HTTP 服务，统一 `/api/v1/*` 契约 | `laetibeat_qq_host/src/main.rs:96-114`、`laetibeat_netease_host/src/main.rs:105-178` |
| 洛雪自定义源 | 进程内 QuickJS 运行时 + 内置平台搜索 | `laetibeat_lx/src/runtime.rs`、`search.rs`、`songlist.rs` |

**关键观察：四种音源没有共享的 `MusicSource` 抽象。** 它们分别通过四套不同 API 暴露给上层：

- 本地：`scanLocalMusicFolder` → `UiLibrary`
- Subsonic：`subsonicSearch3` / `subsonicStreamUrl` → `UiRemoteTrack`
- 在线：`onlineSearchSongs` / `onlineResolveAudio` → `UiTrack`
- LX：`searchLxMusic` / `resolveLxMusicUrl` → `UiLxSearchTrack`

`laetibeat_core/src/model.rs:197-202` 虽然定义了 `AudioSource` trait：

```rust
pub trait AudioSource: Send + Sync {
    fn id(&self) -> String;
    fn get_stream_uri(&self) -> Result<String, String>;
    fn get_track_info(&self) -> Track;
}
```

但全仓库没有实现者/调用者，是**未完成、未使用的抽象**。这直接说明：统一音源抽象目前不存在，需要新建，而不是“补齐”。

---

## 2. 逐模块可复用性评估

### 2.1 `laetibeat_lx`：可复用性最高

**优点：**

- 明确声明不依赖 Flutter/FRB：`lib.rs` 头注释。
- 有独立错误类型 `LxError`（`error.rs`）。
- 运行时带超时/内存/中断保护：`runtime.rs:36` 的 `deadline: Arc<Mutex<Option<Instant>>>`，`install_interrupt_handler`（`runtime.rs:214`）。
- 已实现内置平台搜索（kw/kg/tx/wy/mg）与歌单解析：`search.rs`、`songlist.rs`，且有 27 个测试（`import/store/runtime/search/songlist/utils`）。
- 源持久化独立：`store.rs` 使用 `index.json` + `scripts/`，不依赖数据库。

**问题：**

- 运行时是**同步/阻塞**的（`reqwest::blocking`，`http.rs:6`），由 FRB 同步函数调用。放进 HTTP 服务后必须用专用线程或 `spawn_blocking`，否则会阻塞 tokio worker。这属于工程适配，不是重写。
- `runtime.rs` 注释显示目前“每次操作新建 context”，计划改常驻线程；这会影响并发与性能，需要进一步验证当前实现细节。
- `search.rs` 和 `songlist.rs` 里的平台特化代码（签名、eapi、GBK 解码）与 `laetibeat_netease_host` / `laetibeat_qq_host` 有功能重叠。

**结论：可作为“LX 音源适配器”整体保留，只需加线程模型适配。**

### 2.2 `laetibeat_online`：契约清晰，但覆盖面不足

**优点：**

- 无 Flutter 依赖，职责明确：`lib.rs` 注释“只负责 HTTP/JSON 与 DTO 映射；不包含网易云/QQ 的平台专属逻辑”。
- 有 `OnlineError`（`error.rs`），比 `Result<T, String>` 好。
- 有 HTTPS-only / loopback 重定向策略（`http.rs:36-70`），安全边界清楚。
- DTO 映射集中在 `model.rs`，`OnlineClient` 端点覆盖搜索、歌单、专辑、榜单、URL、歌词、二维码登录等（`musicapi.rs:60-613`）。

**问题：**

- **每次调用都新建客户端**：`OnlineClient::new`（`musicapi.rs:44-47`）内部构建 `reqwest::blocking::Client`，FRB 每个函数都传入 `base_url`/`token` 后新建。没有连接复用。
- `instance_id = format!("musicapi:{}", base_url)`（`musicapi.rs:46`）把“服务地址”当音源实例 id；同一服务切端口就会变成不同实例，影响收藏/统计关联。TODO 里也提到过“随机 instance id 导致听歌足迹为空”的历史问题。
- 端点覆盖不全：Flutter 侧 `online_provider.dart` 里有 **35 处** `_onlineGetData` / `_onlinePostFollowMutation` 直接走 `HttpClient`（`online_provider.dart:1415-1451`），绕过 `laetibeat_online` 与 FRB。说明该 crate 不是唯一入口。
- 仅支持 QQ/网易云两家的共同子集；大量网易云特化接口（艺人、用户、私信、年度报告、scrobble）只在 host 与 Dart 中。

**结论：可作为“在线 host 适配器”的 HTTP 层保留，但需要补全端点、引入共享客户端、把 instance id 改为稳定配置 id。**

### 2.3 `laetibeat_remote`：OpenSubsonic 客户端可靠，但形态是“客户端”

**优点：**

- 对 `opensubsonic = 0.6.1` 做了完整封装，播放、搜索、歌单、收藏、封面、歌词都有。
- 有测试（3 个）。
- `stream_url` 每次生成（`lib.rs:223`），适合服务端按需签发。

**问题：**

- **全局运行时 + 全局客户端注册表**：`RUNTIME: OnceLock<Runtime>`、`CLIENTS: OnceLock<Mutex<HashMap<String, Arc<Client>>>>`（`lib.rs:17-18`）。配置只在内存，Rust 侧不持久化；重启后由 Dart 重新 `configure`。这对“独立服务”是硬伤。
- 所有函数返回 `Result<T, String>`，错误不可结构化。
- 它是 OpenSubsonic **client**。未来要“兼容 OpenSubsonic Server API”，需要另写 server 端路由与 XML/JSON 响应，这部分是新增工作，不能复用。
- 歌词逻辑里混合了本地文件读取、LRCLIB、LiriQo（`get_lyrics` 附近与 `api/lyrics.rs` 的缓存 TTL），边界略杂。

**结论：作为“OpenSubsonic 音源适配器”保留价值高；但需要去掉全局单例，改为由服务持有实例。**

### 2.4 `laetibeat_core`：本地扫描可用，存储层需重做

#### 模型（`model.rs`）

- `Track` 是**本地文件模型**：`SourceType` 只有 `LocalFile(PathBuf)` 与 `Opensubsonic { id }`（`model.rs:191-195`）。
- `id` 对本地是路径/URI，对远端是 Subsonic id；语义随音源变化。
- `Album`/`Artist` 是**扫描后聚合结果**，不是可独立寻址的实体（`cover_track_id`、`track_ids` 都是派生字段）。
- `AudioSource` trait 未使用（见上）。

#### 扫描（`scanner.rs`）

- 基于 `lofty`，支持普通路径与 Android SAF fd（`parse_audio_track_from_file`）。
- 增量扫描靠 `modified_ms` + `file_size` 复用，设计合理。
- 但**扫描结果不落库**：Rust 返回 `MusicLibrary`，Dart 侧序列化成 `library_snapshot.json`（`persistence.dart:214-254`）。独立服务化后，本地库必须有自己的持久化，否则每次启动都要重扫或依赖客户端。

#### 存储（三个 SQLite + 一个 JSON）

| 存储 | 位置 | 设计 |
|---|---|---|
| 远端库缓存 | `remote_library.rs`，`static DB: OnceLock<Mutex<Connection>>`（`:16`） | schema v4，`generation` 同步模型，搜索用 `LIKE` |
| 播放统计 | `stats.rs`，`static DB`（`:7`） | `play_events` + `track_stats` 聚合 |
| 本地歌单 | `local_playlists.rs`，`static STORE`（`:36`） | schema v3，含订阅同步字段 |
| 本地音乐库 | Dart `library_snapshot.json` | 全量 JSON 快照 |

问题：

- **三个独立 DB、三套 `user_version` 迁移、三个进程级单例**，无连接池、无统一事务边界。独立服务多线程/多请求下会争用同一把 `Mutex<Connection>`。
- `init_db(path)` 由 Dart 在 `bootstrap.dart:57/66-67/77-78` 分别传入不同路径，路径与生命周期由客户端决定。
- 本地库在 Dart 侧，和 Rust 的三个 DB 割裂；未来“统一歌曲/专辑/艺人/歌单”需要先解决这个分裂。
- 所有 API 返回 `Result<T, String>`（全仓库 138 处 `Result<_, String>`，188 处 `map_err(...to_string())`），跨 crate 丢失错误语义。

**结论：`scanner.rs`、`metadata.rs`、`stats.rs` 的算法可复用；存储层与模型层建议新建，不复用现有 DB 单例。**

### 2.5 `laetibeat_qq_host` / `laetibeat_netease_host`：可复用但定位是“临时后端”

**QQ host（883 行）：**

- 路由覆盖：搜索、URL、歌词、二维码、音质、平台状态、歌单详情/用户歌单/推荐、专辑、榜单、热门（`main.rs:96-114`）。
- **没有收藏、首页 feed、最近播放、scrobble**。
- 结构清晰，适合作为 QQ 适配器参考实现。

**网易云 host（4632 行）：**

- 路由极多：首页、私人 FM、雷达、艺人、用户、私信、年度报告、听歌统计、scrobble 等（`main.rs:105-178`）。
- 有响应缓存中间件：`should_cache_request`（`main.rs:298-313`）排除用户态/URL/状态类请求。
- `song_url` 做了 `song_url_v1` → 旧 `br` 接口回退，并识别 `freeTrialInfo` 试听（`main.rs:425-486`）。
- scrobble 单独实现（`main.rs:3576`），带登录校验。

**共同问题：**

- 它们是**面向当前 Flutter 需求**的 BFF（Backend for Frontend），不是通用平台适配器：返回结构、错误文案、缓存策略都偏客户端定制。
- 平台逻辑（签名、加密、cookie）与 HTTP 路由耦合在同一个 `main.rs` 里，抽离成本高。
- **许可证风险**：`docs/native-modes-migration.md` 标注 QQ host 参考实现为 `GPL-3.0-only`，网易云为 `WTFPL`，而 `laetibeat_core`/`remote`/`online`/`lx` 是 MIT。若把 host 代码合并进单一 MIT 服务二进制，会改变分发许可证。**需要法务/许可确认**，不能凭代码判断。

**结论：短期保留为独立 sidecar 适配器；长期建议“重写薄适配层 + 复用协议实现”，而不是把 4600 行路由直接搬进核心。**

### 2.6 FRB 门面（`laetibeat_flutter/rust/src/api`）

- `online.rs`：约 40 个函数，全部是 `base_url`/`token` 透传 + DTO 转换，无状态。
- `subsonic.rs`/`library.rs`/`sync.rs`/`lyrics.rs`/`lx.rs`/`playlists.rs`/`stats.rs`：同样以透传与 UI 映射为主。
- 唯一“业务”是 `sync.rs` 的并发保护（`SYNCING: AtomicBool`，`:12`）与歌词缓存 TTL（`lyrics.rs:5-8`）。
- `UiTrack.source` 是 `String`（`simple.rs:46`），`source_id` 是 `String`，跨语言边界丢失类型约束。

**结论：FRB 层本身不承载核心业务，价值在“证明核心 crate 可以脱离 Flutter 编译”。服务化时应把它降级为可选适配层，而不是核心入口。**

### 2.7 Flutter 侧：真正的问题所在

**播放解析在 Dart：`player_provider.dart:1038-1172`**

- 在线：调 `onlineResolveAudio`，失败/试听时走 LX 后备（`:1043-1083`）。
- LX：自己构造音质阶梯、URL TTL 缓存、逐档重试（`:1085-1147`）。
- Subsonic：`subsonicStreamUrl` + 重连重试（`:1149-1165`）。
- 请求头按平台硬编码 Referer/UA（`:1174-1189`）。

这意味着：**“播放解析策略”是客户端逻辑，不是服务能力。** 未来要支持 CLI、Docker、其他客户端，这段必须迁回 Rust。

**在线业务在 Dart：`online_provider.dart`**

- 35 处直接 `HttpClient` 调 `/api/v1/*`，包括用户等级、关注、私信、播放列表变更等。
- 这些接口既不在 `laetibeat_online`，也不在 FRB 门面，形成“第二套在线客户端”。

**本地库快照在 Dart：`persistence.dart:214`**

- `library_snapshot.json` 是本地音乐库的唯一持久化；Rust 侧没有本地库 DB。
- 独立服务化后，本地库必须迁到 Rust/SQLite，否则服务无法独立启动。

---

## 3. 统一数据模型评估

当前至少有五套“歌曲”表示：

| 类型 | 位置 | 关键字段 | 问题 |
|---|---|---|---|
| `Track` | `core/model.rs:109` | `id`, `relative_path`, `source_type` | 只支持本地/Subsonic；id 是路径 |
| `UiTrack` | `flutter/rust/api/simple.rs:23` | `source: String`, `source_id`, `source_extra_json` | 跨边界丢类型；`duration` 是字符串 |
| `OnlineTrack` | `online/model.rs:148` | `source`, `platform_id`, `extra_json` | 无艺人/专辑 id 归一 |
| `RemoteTrack` | `remote/lib.rs:71` | Subsonic 字段 | 与 `UiTrack` 手工映射 |
| `LxSearchTrack` / `LxMusicInfo` | `lx/search.rs`, `lx/models.rs` | `source`, `id`, `singer: String` | 歌手是拼接字符串 |

**结论：现有模型不能直接作为“统一歌曲/艺人/专辑/歌单/歌词/音源信息/播放资源”模型。** 需要新建领域模型，至少明确：

- `TrackId { source: SourceId, platform_id: String }`，而不是裸 `String`；
- `ArtistId` / `AlbumId` / `PlaylistId` 同样带来源；
- `Artist` 支持多艺人（现在是 `"、"` 拼接）；
- `AudioSourceInfo` 与 `PlaybackResource` 分离（音源元信息 vs 一次性 URL/headers/试听标记）；
- `LyricDocument` 区分原文/翻译/音译/逐字；
- `Track` 不再携带 `PathBuf` 这类本地实现细节，改为 `MediaLocation` 枚举。

这不是“过度设计”，而是当前五套模型已经证明的必需边界。

---

## 4. 问题清单（按优先级）

### P0：阻碍“独立服务”的问题

| # | 问题 | 证据 |
|---|---|---|
| 1 | 播放解析/音质阶梯/URL 缓存/LX 后备在 Dart | `player_provider.dart:1038-1244` |
| 2 | 在线接口存在两套客户端，35 处 Dart 直连 HTTP | `online_provider.dart:1415-1451` 及其调用点 |
| 3 | 本地音乐库持久化在 Dart JSON，Rust 无本地库 | `persistence.dart:214-254` |
| 4 | 配置不持久化在 Rust：Subsonic/online 客户端每次重建 | `remote/lib.rs:17-18`、`online/musicapi.rs:44-47` |
| 5 | 三个进程级 `Mutex<Connection>` 单例，无连接池/统一事务 | `remote_library.rs:16`、`stats.rs:7`、`local_playlists.rs:36` |
| 6 | 统一音源抽象不存在，`AudioSource` 未使用 | `model.rs:197-202` |
| 7 | 五套歌曲模型、ID 语义不一致 | 见第 3 节 |

### P1：影响可维护性/正确性

| # | 问题 | 证据 |
|---|---|---|
| 8 | 错误统一 `String` 化，丢失可重试/未授权/未配置等语义 | 138 处 `Result<_, String>` |
| 9 | `instance_id` 依赖 base_url，端口变化即变实例 | `musicapi.rs:46` |
| 10 | QQ host 功能缺口：无收藏/首页/最近播放 | `qq_host/main.rs:96-114` |
| 11 | 网易云 host 平台逻辑与路由耦合，4600 行单文件 | `netease_host/main.rs` |
| 12 | LX 运行时同步阻塞，接入 async 服务需改造 | `lx/http.rs:6`、`lx/runtime.rs` |
| 13 | 歌词逻辑分散：core 缓存、remote LRCLIB、Dart TTL | `remote_library.rs:644`、`remote/lib.rs:749`、`api/lyrics.rs:5-8` |
| 14 | 许可证边界不清（GPL host vs MIT 核心） | `docs/native-modes-migration.md` |

### P2：工程债

| # | 问题 | 证据 |
|---|---|---|
| 15 | `duration` 在 `UiTrack` 是 `"03:24"` 字符串 | `simple.rs:40` |
| 16 | 搜索用 `LIKE %q%`，无 FTS/索引策略（远端库） | `remote_library.rs:1141+` |
| 17 | 大量跨 crate DTO 手工映射，重复字段 | `api/*.rs` |
| 18 | 测试集中在 LX/online，host 仅 8 个测试，服务层无集成测试 | 测试统计 |

---

## 5. 是否适合发展为独立 Music Service 核心？

**结论：具备“代码资产”，不具备“当前形态”。**

有利条件：

- `laetibeat_lx`、`laetibeat_online`、`laetibeat_remote` 已不依赖 Flutter，可独立编译。
- 音源协议实现（签名、加密、QuickJS、OpenSubsonic）已经过真实使用验证。
- sidecar 契约（`/api/v1/*`）已经存在，说明“HTTP 化”并非从零开始。
- 本地扫描、增量复用、统计聚合算法可用。

不利条件：

- 服务入口、配置、存储、播放策略都在客户端侧。
- 没有统一的领域模型与音源端口。
- 当前 sidecar 生命周期由 Flutter 控制，不是常驻服务。
- 未来要兼容 OpenSubsonic **Server** API，现有代码只是 client，需要新增。

因此正确表述是：**“可以演进为独立核心，但需要一次以领域模型和端口为中心的重整，而不是给现有 crate 加一层 HTTP。”**

---

## 6. 目标架构建议（不过度设计）

### 6.1 分层

```text
laetibeat_domain        纯类型 + trait/端口（无 IO）
laetibeat_sources       适配器：local / subsonic / online-host / lx
laetibeat_storage       SQLite 仓储（单一连接管理）
laetibeat_service       用例编排：搜索、详情、播放解析、歌词、歌单、收藏
laetibeat_server        axum REST + 可选 OpenSubsonic 兼容层
laetibeat_client_ffi    可选：给 Flutter/UniFFI 的原生接口
```

不要为每个音源建一个 crate，也不要引入复杂 DI 框架。用**枚举分发 + 少量 trait**即可：

```rust
pub trait MusicSource: Send + Sync {
    fn id(&self) -> SourceId;
    fn capabilities(&self) -> Capabilities;
    fn search(&self, query: SearchQuery) -> Result<SearchPage, SourceError>;
    fn track(&self, id: &PlatformTrackId) -> Result<TrackDetail, SourceError>;
    fn resolve(&self, id: &PlatformTrackId, q: Quality) -> Result<PlaybackResource, SourceError>;
    fn lyric(&self, id: &PlatformTrackId) -> Result<LyricDocument, SourceError>;
    fn playlists(&self) -> Result<Vec<Playlist>, SourceError>;
}
```

只在“确实有多种实现且需要运行时替换”的地方用 trait；本地/Subsonic/在线/LX 恰好符合。

### 6.2 关键端口

| 端口 | 职责 | 复用来源 |
|---|---|---|
| `MusicSource` | 搜索/详情/播放/歌词/歌单 | 包装现有四套实现 |
| `LibraryStore` | 本地库、远端库、歌单、收藏 | 重写 SQLite 层，复用 schema 思路 |
| `PlaybackResolver` | 音质阶梯、试听判定、LX 后备、URL TTL | 从 `player_provider.dart` 迁回 |
| `LyricService` | 本地/内嵌/平台/LRCLIB/LiriQo 统一策略 | 复用 `remote` + `core` 缓存 |
| `EventStore` | 播放事件、scrobble、统计 | 复用 `stats.rs` |
| `SourceRegistry` | 配置持久化、实例 id、启停 | 新建 |

### 6.3 API 设计

- 自定义 REST：`/v1/search`、`/v1/tracks/{source}/{id}`、`/v1/playback`、`/v1/lyrics`、`/v1/playlists`、`/v1/favorites`、`/v1/sources`。
- OpenSubsonic 兼容层单独实现，映射到同一 service；不要污染内部模型。
- 错误统一为 `{ code, message, retryable }`，内部用 `thiserror` 枚举。
- 鉴权抽象为 `AuthContext`，本地默认无鉴权，远程可加 Bearer。

### 6.4 存储

建议**一个 SQLite 文件 + 模块化表 + 单一连接管理器**（WAL、忙等待、事务封装），而不是继续三个 `OnceLock`：

```text
local_tracks / local_albums / local_artists
remote_* (source_id, generation)
playlists / playlist_items
favorites
play_events / track_stats
lyrics_cache
source_configs
```

迁移可在启动时按 `user_version` 顺序执行。连接用 `r2d2_sqlite` 或自写 `Mutex<Connection>` 均可，但必须由 service 持有，不能是全局静态。

### 6.5 进程模型

- 第一阶段：单进程，在线 host 仍作为外部 sidecar（保留现有契约），LX 用专用阻塞线程池。
- 第二阶段：把 host 的协议实现抽成库，进程内调用；sidecar 仅作为兼容模式。
- 第三阶段：Docker/桌面/移动复用同一 `laetibeat_server` 或 `laetibeat_client_ffi`。

不要现在就为 Docker/移动端做多进程编排；先把核心边界做对。

---

## 7. 迁移成本估算

| 工作项 | 规模 | 风险 | 说明 |
|---|---|---|---|
| 新建 domain 模型 + 错误类型 | 中 | 低 | 纯新增，不动旧代码 |
| `MusicSource` 四个适配器 | 中大 | 中 | 本地/Subsonic 简单；online 需补端点；LX 需线程适配 |
| 播放解析迁回 Rust | 中 | 中 | 需覆盖音质阶梯、试听、LX 后备、URL TTL |
| 统一存储层 | 中大 | 中高 | 三库合并、迁移、并发 |
| HTTP server + 鉴权 | 中 | 低 | axum 现成 |
| Flutter 调用层切换 | 中大 | 中 | 可先双轨：FRB 保留，新增 HTTP client |
| 在线 host 端点补全/重构 | 大 | 高 | 网易云 4600 行，建议逐步抽协议层 |
| OpenSubsonic Server API | 大 | 中 | 新增，非迁移 |
| 测试与回归 | 中大 | 中 | 需要服务级集成测试 |

粗略量级：**核心服务化（不含 OpenSubsonic Server）约 6–10 人周；含 host 重构与客户端切换约 3–6 人月。** 这是基于代码体量与耦合度的估算，不是精确排期。

---

## 8. 实施路线（建议）

**Phase 0：冻结边界（1 周）**

- 新建 `laetibeat_domain`：`TrackId`、`SourceId`、`Track`、`Artist`、`Album`、`Playlist`、`LyricDocument`、`PlaybackResource`、`SourceError`。
- 不接入任何现有代码，只写单元测试。

**Phase 1：只读服务（2–3 周）**

- `laetibeat_sources` 实现 local + subsonic + online 的 search/detail/lyric。
- `laetibeat_server` 提供 `/v1/search`、`/v1/tracks`、`/v1/lyrics`。
- 配置从文件/环境加载，替换全局单例。
- 此时 Flutter 仍走 FRB，服务可独立 curl 验证。

**Phase 2：播放解析与存储（2–3 周）**

- 把 `player_provider.dart` 的音质阶梯/试听/LX 后备迁入 `PlaybackResolver`。
- 统一 SQLite 存储，迁移三个库 + 本地库。
- 提供 `/v1/playback`、`/v1/playlists`、`/v1/favorites`、`/v1/events`。

**Phase 3：客户端切换（2–4 周）**

- Flutter 新增 HTTP client，逐模块替换 FRB 调用；FRB 保留为回退。
- 移除 Dart 直连 `/api/v1/*` 的 35 处调用。

**Phase 4：host 收敛（持续）**

- 把 QQ/网易云协议实现抽成库；sidecar 变为兼容入口。
- 评估许可证后再决定是否合并进主二进制。

**Phase 5：OpenSubsonic Server 兼容**

- 独立 `laetibeat_open_subsonic` facade，映射到 service。

---

## 9. A / B / C 方案对比

| 维度 | A：保留现有后端逐步重构 | B：保留有效模块，重整核心 | C：重新开发，旧项目仅参考 |
|---|---|---|---|
| 核心思路 | 在现有 crate 上加 HTTP/抽象 | 新建 domain/service，复用适配器与算法 | 全新代码库 |
| 复用率 | 高（但复用错边界） | 高（复用对的模块） | 低 |
| 统一模型 | 容易被 `Track`/`UiTrack` 绑架 | 可干净设计 | 可干净设计 |
| 播放解析迁回 | 容易继续留在 Dart | 明确迁回 | 需重写 |
| 存储改造 | 三库单例难拆 | 可新建仓储并迁移 | 全新 |
| 工期 | 中 | 中高 | 高 |
| 风险 | 架构反复、边改边还债 | 边界清晰、可并行 | 重复踩坑、LX/host 重写 |
| 对 Flutter 影响 | 大（边改边破） | 可控（双轨过渡） | 大 |
| 许可证 | 混合风险 | 可控（适配器隔离） | 可控 |
| 适合度 | 低 | **高** | 低 |

### 推荐：B

理由：

1. **现有代码的价值集中在“协议适配器”，不在“应用架构”。** `laetibeat_lx`、`laetibeat_online`、`laetibeat_remote` 正好是适配器。
2. **A 的问题是不可逆的边界污染**：如果继续在 `laetibeat_core` 上加 trait，`Track` 的路径语义、`UiTrack` 的字符串 source、FRB 的无状态透传都会持续回流。
3. **C 的问题是把已验证的坑重踩一遍**：QuickJS 宿主、QQ/网易云签名、OpenSubsonic 兼容、GBK/eapi 这些细节，重写成本远高于抽取。
4. **B 可以用双轨降低风险**：新服务先只读，Flutter 继续走 FRB；验证后再切播放与存储。这符合“不过度设计、不提前实现不需要的平台适配”。

**B 的具体落点：**

- 新建 `laetibeat_domain` + `laetibeat_service` + `laetibeat_server`；
- `laetibeat_lx` / `laetibeat_remote` / `laetibeat_online` 作为适配器依赖，**不修改其协议实现**；
- `laetibeat_core` 只保留 `scanner` / `metadata` / `stats` 算法，存储与模型迁出；
- `laetibeat_qq_host` / `laetibeat_netease_host` 短期保留为 sidecar，长期抽协议层；
- FRB 降级为 `laetibeat_client_ffi` 的可选实现。

---

## 10. 需要进一步验证的点

1. `laetibeat_lx` 运行时是否真的每次操作新建 QuickJS context；常驻线程改造的并发安全性。
2. `laetibeat_netease_host` 的缓存中间件完整键设计（是否包含用户态、cookie、分页参数）。
3. `laetibeat_remote` 的歌词回退顺序与 LRCLIB/LiriQo 的命中策略是否与 `api/lyrics.rs` 重复。
4. `laetibeat_qq_host` 与 `laetibeat_lx` 在 QQ 平台实现上的重叠度，是否存在可合并的协议层。
5. 许可证：GPL-3.0 的 QQ host 代码与 MIT 核心合并/分发边界，需要法务确认。
6. Flutter 侧 35 处直连 HTTP 的完整清单与各自是否可以由 `laetibeat_online` 覆盖。
7. `library_snapshot.json` 的 schema 与迁移策略，迁入 SQLite 时的字段兼容性。
8. 现有测试是否覆盖 sidecar 契约（`/api/v1/*` 的请求/响应形状），以及服务化后的兼容性。
9. OpenSubsonic Server API 的目标子集（认证、浏览、流、歌词、歌单、scrobble），需要产品确认优先级。

---

## 11. 一句话总结

**Laetibeat 已经拥有“可用的音源协议实现”，但还没有“音乐服务核心”。**
最稳妥的演进方式是 **B：以现有适配器为输入，新建领域模型、用例层、存储层与 HTTP 入口，把 Flutter 降级为客户端之一**；而不是继续在现有 crate 上叠加抽象，也不是抛弃已经验证过的 LX/host 代码重写。

---

## 附录：本次评估实际阅读的主要文件

- 根目录：`Cargo.toml`、`ARCHITECTURE.md`、`PLAN.md`、`TODO.md`、`docs/native-modes-migration.md`
- `laetibeat_core`：`lib.rs`、`model.rs`、`scanner.rs`、`metadata.rs`、`remote_library.rs`、`local_playlists.rs`、`stats.rs`
- `laetibeat_remote`：`lib.rs`（客户端、注册表、歌词）
- `laetibeat_online`：`lib.rs`、`error.rs`、`http.rs`、`model.rs`、`musicapi.rs`
- `laetibeat_lx`：`lib.rs`、`runtime.rs`、`search.rs`、`songlist.rs`、`manager.rs`、`store.rs`、`models.rs`、`http.rs`
- `laetibeat_qq_host`：`main.rs`
- `laetibeat_netease_host`：`main.rs`（路由、缓存、song_url、scrobble、搜索映射）
- `laetibeat_flutter/rust`：`api/{simple,online,subsonic,lx,library,lyrics,sync,playlists,stats}.rs`、`Cargo.toml`
- Flutter：`lib/app/{app_mode,bootstrap}.dart`、`lib/widgets/player/player_provider.dart`、`lib/widgets/player/lx_search_provider.dart`、`lib/widgets/settings/{online_provider,favorites_provider,music_library_provider,persistence,subsonic_provider,remote_sync_provider,mode_host}.dart`
