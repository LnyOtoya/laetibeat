# Changelog

## [Unreleased]

### Fixed

- 网易云免费用户收到试听 URL 时，若启用 LX 后备则改用洛雪完整音源；后备解析失败时明确报错，不再播放试听片段。
- 修复网易云心动模式推荐响应中的 `songInfo` 嵌套元数据未映射，导致播放器标题、歌手和封面缺失。

## [1.2.0] - 2026-11-28

### Added

- UI Skin 骨架：`ui.skin` 持久化、`AppSkin` 契约与注册表；默认皮肤仍为 Material 3 Expressive。
- 移动端一级导航按音源模式动态变化：本地 1 个、Subsonic / QQ / 网易云 2 个，并自动落到模式默认页；最近、统计、一起听、设置移至 AppBar actions。
- 网易云首页接入 `/homepage/block/page` 动态 feed：支持 `refresh`、`cursor`，渲染推荐歌单、猜你喜欢、雷达歌单、新歌新碟等 block。
- 网易云首页顶部新增可横向滑动的六卡快捷入口：今日推荐、心动模式、歌单推荐、漫游、雷达歌单、相似歌曲；今日推荐进入每日推荐页，歌单/雷达进入列表页，其余直接播放。
- 网易云首页重构：顶部轮播、私人 FM、横向推荐歌单、个性化推荐、排行榜网格、雷达面板、下拉刷新。
- 网易云首页新增「私人 FM」区块：采用 Subsonic「为你发现」布局，展示 3 首私人 FM 歌曲，支持换一批、播放全部与下拉刷新。
- 移除「根据你喜爱的歌曲推荐」区域。
- 首页雷达歌单固定展示私人 / 时光 / 宝藏 / 新歌四个（ID 固定），标题与封面来自账号当日数据，每日刷新；不再使用用户歌单名称白名单。
- 在线页面使用 host 磁盘响应缓存：切换页面与重启程序展示上次内容，只有下拉刷新会清空缓存并重新请求。
- 网易云媒体库顶部新增账号信息卡：头像、会员 chips、昵称、三行签名，以及关注/粉丝/等级/听歌时长入口。
- 网易云媒体库改为「我的音乐」：我喜欢的音乐、创建/收藏的歌单、收藏的专辑、已下载；内容按接口默认分页加载。
- 在线歌单 / 专辑 / 收藏列表支持分页与滚动加载更多：我喜欢的音乐和歌单/专辑歌曲每页 50，创建/收藏歌单每页 30，收藏专辑每页 25。
- 网易云在线页面 AppBar 与 Subsonic 对齐：一级页使用 `AppPageBar.subpage`（搜索/排序/布局切换），歌单、专辑、喜欢歌曲详情页使用 `AppPageBar.detail` + 大封面。
- 网易云详情页歌曲列表改用 `M3ESegmentedList`，并根据封面主色生成 Material You 配色。
- 我喜欢的音乐详情页新增创建者行、歌曲数/播放次数统计，以及 cookie4sided 随机 + 图标播放/暂停按钮组；歌曲封面增大、标题单行省略。
- 媒体库分段列表下方新增统一「设置」入口，所有音乐模式可用，避免首页内容为空时无法进入设置。
- 创建/收藏歌单详情新增 verySunny 收藏按钮和歌单简介容器；收藏专辑详情新增收藏按钮、艺术家、发行时间与「专辑详情」容器。
- 首页推荐歌单改为 Metrolist 风格横向卡片行，封面使用接口返回图，标题与副标题单行省略。
- 原发现页推荐歌单迁入首页并更名为「个性化推荐」，与首页推荐歌单共用横向卡片样式。
- 原发现页排行榜迁入首页，参考 Metrolist 曲风流派区域，使用两行横向 tonal 网格。
- 新增 `docs/mode-pages.md` 记录导航与页面内容矩阵。
- 新增 design_system_smoke_test.dart，覆盖 Google Sans Flex 与 Noto CJK 字体回退配置。

### Removed

- 移除发现页及其底部导航入口、路由和平台切换状态；在线模式底部导航改为「首页 / 媒体库」。

### Fixed

- 修复冷启动时在线 sidecar 尚未就绪导致播放封面不再加载的问题；封面来源按音源优先分派，避免 LX 的 URL 封面被误交给在线代理。
- 降低底部导航的滚动敏感度：忽略水平滚动，累计垂直滚动超过 40dp 后才开始隐藏。
- 修复滚动隐藏底部导航时 MiniPlayer 移入导航栏区域后，播放控制按钮点击穿透的问题。
- 首页与媒体库一级 AppBar 使用系统 Material You `surfaceContainer` 角色，不再跟随 MiniPlayer 或专辑封面主色变化。
- 移动端页面导航统一使用 root Navigator；Tab 切换改为 Shell 目的地状态，详情、设置与全屏播放器按同一栈返回，修复播放器返回后系统返回跳出应用的问题。
- 修复 QQ / 网易云模式下搜索被误判为“当前模式不提供在线搜索”。
- 网易云首页与雷达接口要求真实登录，未登录直接提示登录；移除游客 token 与匿名首页 feed。
- 私人 FM 大卡与小卡不再重复：host 连续拉取多批去重补足数量，小卡从第 2 首开始展示。
- 网易云封面经本机 host 图片代理加载，修复部分封面因 CDN 403 显示占位的问题。
- 修复「我喜欢的音乐」一次性拉取全部歌曲的问题：歌单详情改为 trackIds + 分页歌曲详情，避免超大响应和重复全量请求。
- 修复账号歌单按 created / collected 过滤后分页偏移错误导致翻页漏数据的问题。

### Changed

- 全局 Flutter `textTheme` 和 `primaryTextTheme` 统一使用 Google Sans Flex，并配置 Noto CJK 字体回退，确保普通 Flutter Text 与 Material 控件使用一致的字体体系。
- 字体名称统一引用主题 Token，避免字体配置分散。
- 主页分区标题改用主题 `primary` 色，其他页面的 `AppSectionHeader` 默认外观保持不变。
- 详情页列表主标题改用当前详情主题色，辅助文字统一使用 `onSurface`，提高可读性。
- 封面歌曲列表保留与容器配对的主题颜色，并增强辅助文字对比度。
- 艺术家详情分区标题、洛雪歌单信息标题和本地专辑信息标题统一使用主题强调色。
- 媒体库昵称改用主题 `primary` 色，个人签名改用 `onSurface` 色。

## [1.1.0] - 2026-11-27

### Upgrade Notice

- 在线音源后端从 go-music-api 切换为 QQ / 网易云独立 Rust sidecar。
- 旧「内置服务 / 远程服务」配置不再使用；首次升级后请在「设置 → 音源模式」选择 QQ 或网易云。
- 在线账号 Cookie / Credential 目录变更，需要重新扫码登录。
- 本地 / Subsonic 模式不启动在线 sidecar。

### Added

- 音源模式：本地 / Subsonic / QQ / 网易云，持久化 `app.mode`。
- QQ / 网易云独立 Rust sidecar 的启动、停止、重启与切换；切换前暂停播放。
- 按模式隔离数据目录 `modes/{qq,netease}`，切回时恢复 Cookie / Credential。
- 设置页「音源模式」入口、sidecar 状态与开发期 host 路径覆盖。
- 搜索、播放、歌词、歌单、专辑、榜单、热门、二维码登录按模式切换。
- 发现页与账号列表跟随当前模式。
- Android jniLibs / Linux bundle 打包 QQ 与网易云 Rust host。
- Gradle / CMake / CI / release 许可证接入双 host。

### Removed

- 删除 `laetibeat_musicapi_host`、`third_party/music-lib` 与 Go 打包 / CI 链路。
- 删除旧 `onlineHostProvider` 与 builtin / remote 服务地址配置。

### Changed

- `laetibeat_online` 保留为两个 Rust host 的统一客户端。
- 在线设置只保留音质、LX 后备与账号；服务地址由模式 sidecar 提供。

## [1.0.2] - 2026-11-27

### Added

- 内置 go-music-api host：Android arm64/armv7/x86_64 与 Linux x64 随 App 分发，无需额外部署。
- 网易云 / QQ 统一在线音源：搜索、歌单、专辑、榜单、热门、播放、LRC。
- 网易云 / QQ / 微信扫码登录、账号状态、退出登录与「我的歌单」。
- 发现页平台切换、推荐歌单、排行榜、热门歌曲。
- 在线音频 HTTPS-only 本机转发器与 LX fallback。

### Changed

- 移除旧网易云 Node API 客户端、页面、Cookie 存储与兼容层。
- 在线音源设置支持「内置服务 / 远程服务」两种模式。
- 网易云搜索改用 go-music-api 的 weapi 实现（music-lib 本地补丁）。

### Security

- 远程 host 强制 HTTPS + Bearer token；本机 host 仅绑定 loopback。
- 屏蔽封面代理、Cookie 明文接口、Swagger 与旧 `/music/*` 路由。
- 内置 host 使用随机端口 / 随机 token，并在 App 退出后自动清理。

## [1.0.1] - 2026-11-27

### Security

- 网易云音源强制通过 HTTPS 请求，阻止 HTTPS 音源重定向降级到 HTTP；其他音源行为不变。

### Changed

- 网易云音频播放通过本机 loopback 转发器处理，并保留 Range 请求支持 seek。
- Debug 网络日志不输出带签名参数的完整音源 URL。

## [1.0.0] - 2026-11-26

### Added

- 首个正式版本。
- 本地音乐扫描、播放、封面、歌词与统计。
- OpenSubsonic / Navidrome 在线媒体库。
- 洛雪 LX 音源宿主与多平台搜索播放。
- 网易云在线音乐：搜索、登录、歌单、专辑、艺人、每日推荐。
- 发现页：登录后推荐卡片、动态区块、下拉刷新与封面缓存。
- 移动端首页、发现、媒体库、统计四个底部入口。
- 设置页显示安装包真实版本号。

### Fixed

- 修复网易云封面缓存并发写入/淘汰失败。
- 详情页封面与取色改为预取、渐进渲染和平滑主题过渡。
