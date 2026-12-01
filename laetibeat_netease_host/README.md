# laetibeat_netease_host

Laetibeat 的网易云音乐本地 host。基于
[`ncm-api-rs`](https://github.com/SPlayer-Dev/ncm-api-rs) 的纯 Rust SDK，
作为独立 sidecar 运行，不依赖 Node / Python / Docker / NAS。

> 当前为 N2 spike：已接搜索、播放 URL、歌词、二维码登录与 Cookie 持久化；
> Flutter 尚未接入。

## 构建

```bash
# Linux
cargo build --release -p laetibeat_netease_host

# Android arm64（NDK 28）
NDK=$ANDROID_SDK/ndk/28.2.13676358
BIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
CC_aarch64_linux_android=$BIN/aarch64-linux-android24-clang \
AR_aarch64_linux_android=$BIN/llvm-ar \
RANLIB_aarch64_linux_android=$BIN/llvm-ranlib \
CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER=$BIN/aarch64-linux-android24-clang \
cargo build --release -p laetibeat_netease_host --target aarch64-linux-android
```

## 运行

```bash
LAETIBEAT_MUSICAPI_ADDR=127.0.0.1:0 \
LAETIBEAT_MUSICAPI_TOKEN=secret \
LAETIBEAT_MUSICAPI_DATA_DIR="$HOME/.local/share/laetibeat/netease" \
./laetibeat_netease_host
```

启动后 stdout 输出：

```text
LAETIBEAT_MUSICAPI_LISTEN=127.0.0.1:PORT
```

所有请求需要：

```text
Authorization: Bearer secret
```

环境变量：

| 变量 | 默认 | 说明 |
|---|---|---|
| `LAETIBEAT_NETEASE_ADDR` / `LAETIBEAT_MUSICAPI_ADDR` | `127.0.0.1:0` | 监听地址 |
| `LAETIBEAT_NETEASE_TOKEN` / `LAETIBEAT_MUSICAPI_TOKEN` | 空 | Bearer token；非 loopback 时必须 |
| `LAETIBEAT_NETEASE_DATA_DIR` / `LAETIBEAT_MUSICAPI_DATA_DIR` | `.laetibeat-netease` | 数据目录 |
| `LAETIBEAT_MUSICAPI_PARENT_PID` | 空 | 父进程退出后自动退出 |

数据目录：

```text
cookies.json    登录 Cookie（0600）
```

未登录时 host 会自动注册游客 token；游客 token 不写入 `cookies.json`。

## 当前 HTTP API

### 健康检查

```http
GET /laetibeat/health
```

### 搜索

```http
GET /api/v1/music/search?q=稻香&type=song|playlist|album|artist&limit=10&offset=0
```

返回 ncm-api-rs 的原始 `body`，放在 `data` 下。

### 播放 URL

```http
GET /api/v1/music/url?id=3404293607&quality=high|standard|lossless|hires
```

先尝试 `song_url_v1`；失败时回退到旧的 `br=999000` 接口。返回值中包含实际
`quality`、`url` 和 `is_preview`。`is_preview` 根据网易云响应中的非空
`freeTrialInfo` 标记试听片段；网易云返回的 URL 通常为 HTTP，由 App 的
HTTPS-only 转发器处理。

### 心动模式推荐

```http
GET /api/v1/recommend/intelligence?id=3404293607&pid=123&sid=3404293607&count=10
```

网易云响应中的推荐项将歌曲元数据包装在 `songInfo` 中。Host 会先提取
`songInfo`，再转换为统一歌曲字段；若嵌套对象没有歌曲 ID，则使用外层推荐项的 ID。

### 最近播放歌曲

```http
GET /api/v1/user/recent/songs?limit=100
```

需要登录网易云账号。Host 调用网易云 `/api/play-record/song/list`，并将曲目列表
归一化到 `data.songs`；该账号私有接口不写入 host 的响应缓存。

### 听歌记录上报

```http
POST /api/v1/user/scrobble?id=3404293607&time=30
```

需要登录网易云账号。`time` 为实际收听时长（秒）。曲目结束或切歌时，若收听已达到播放统计阈值，
且实际播放的是网易云原生全曲（非试听、非 LX 后备），Host 先提交 `startplay`（写入最近播放），
再提交 `play`（更新听歌统计）。

### 歌曲、歌单与专辑收藏

以下接口需要登录网易云账号。收藏状态由账号数据读取，不写入 host 响应缓存。

```http
GET  /api/v1/user/liked/songs
POST /api/v1/user/like?id=3404293607&liked=true
GET  /api/v1/playlist/status?id=123
POST /api/v1/playlist/subscribe?id=123&collected=true
GET  /api/v1/album/status?id=456
POST /api/v1/album/subscribe?id=456&collected=true
```

歌曲状态返回 `data.ids`；歌单 / 专辑状态返回 `data.is_favorite`。变更接口的
`collected` 或 `liked` 为 `false` 时取消收藏。

### 歌词

```http
GET /api/v1/music/lyric?id=3404293607
```

返回 `lyric` 与 `trans`。

### 二维码登录

```http
GET /api/v1/login/qr
GET /api/v1/login/qr/status?key=...
```

二维码只返回 `qrurl`（网易云登录链接），由 App 使用 `qr_flutter` 渲染。

状态：`waiting` / `scanned` / `success` / `expired` / `failed`。


## laetibeat_online 兼容层

N4 起，现有 `laetibeat_online` 客户端可直接指向本 host。兼容端点：

```text
GET    /api/v1/music/search?q=&type=song|playlist|album&sources=netease&limit=&offset=
GET    /api/v1/music/url?source=netease&id=&quality=
GET    /api/v1/music/lyric?source=netease&id=
GET    /api/v1/recommend/intelligence?source=netease&id=&pid=&sid=&count=
GET    /api/v1/user/recent/songs?source=netease&limit=
POST   /api/v1/user/scrobble?source=netease&id=&time=
GET    /api/v1/user/liked/songs
POST   /api/v1/user/like?id=&liked=
GET    /api/v1/playlist/status?id=
POST   /api/v1/playlist/subscribe?id=&collected=
GET    /api/v1/album/status?id=
POST   /api/v1/album/subscribe?id=&collected=
GET    /api/v1/music/qualities
GET    /api/v1/playlist/detail?source=netease&id=
GET    /api/v1/album/detail?source=netease&id=
GET    /api/v1/playlist/user?source=netease&page=&limit=
GET    /api/v1/playlist/recommend?sources=netease
GET    /api/v1/ranking/toplists?sources=netease
GET    /api/v1/ranking/toplist?source=netease&toplist_id=
GET    /api/v1/ranking/hot?source=netease&limit=
GET    /laetibeat/system/platforms
DELETE /laetibeat/system/platforms/netease
POST   /api/v1/system/qr_login/netease
GET    /api/v1/system/qr_login/netease?key=
```

所有 envelope 使用 `code=200`；`data` 结构与 go-music-api 客户端 DTO 对齐。

## 安全

- 默认只绑定 loopback
- 非 loopback + 空 token 拒绝启动
- Bearer token 常量时间比较
- 请求体上限 4 MiB
- 不添加 CORS
- 访问日志只记录 method/path/status/duration，不记录 query

## 许可证

Host 代码 MIT；依赖 `ncm-api-rs` 为 WTFPL。详见 `LICENSE` 与
`THIRD_PARTY_NOTICES.md`。
