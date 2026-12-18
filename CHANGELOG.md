# Changelog

## [Unreleased]

### Added

- 重构 `pages/features/layout`：页面按皮肤收敛到 `lib/pages/expressive/{desktop,mobile}` 与 `lib/pages/spotify/{desktop,mobile}`；业务 Provider 迁入 `lib/features/**`；设计资源按 `lib/skins/expressive/**` 与 `lib/skins/spotify/**` 分离；新增 `lib/app/app_size.dart` 作为唯一窗口断点来源，并抽取共享设置选择器、皮肤设置、更新服务、缓存动作、LX 播放 UI 等共享组件。
- 新增 Spotify 桌面端完整 Mock UI（以 `reference/ytspot` 与 `styles.css` 为基准）：像素审计对齐；Explore、Mood、More、Downloads、Transfer、独立 Lyrics 路由、搜索最近/空结果、队列与 Now Playing 菜单、右键菜单、快捷键、滚动恢复、窗口拖拽调宽、Transfer 流程；新增 `MockSpotifyShell` 稳定性与真实壳稳定性测试。
- 网易云 host 新增接口：`/api/v1/style/list`、`/api/v1/album/newest`、`/api/v1/album/new`（地区/分页）、`/api/v1/user/recent/artists`（最近歌曲聚合艺术家）、`/api/v1/playlist/update`、`/api/v1/playlist/delete`；`/api/v1/playlist/create` 支持创建空歌单；曲目映射补充 `artist_id`。
- 共享在线层新增 `OnlineStyleTag`、`OnlineAlbumNewPage`、`onlineStyleListProvider`、`onlineAlbumNewestProvider`、`onlineAlbumNewProvider`、`onlineNeteaseRecentArtistsProvider`、`onlineHomeRecommendedPlaylistsProvider`，以及网易云歌单创建/改名/更新简介/删除和歌单曲目写后失效逻辑。
- Spotify 桌面统一使用 Mock 壳 UI，通过 `spotifyMockPreviewProvider`（默认关闭）切换真实数据与 Mock 预览数据；真实模式接入首页（chips/shelves/新发行/全部新碟）、搜索、左侧音乐库（固定我喜欢的音乐、隐藏已下载、混排歌单/艺术家/专辑、关注艺术家、创建/编辑/删除歌单、收藏/关注）、歌单详情搜索/排序/编辑详情/添加歌曲/移除歌曲、播放队列与播放器控制、关于艺术家卡片、添加到播放列表弹窗、真实同步歌词（LRC 解析/翻译/罗马音/自动滚动/点击 seek/歌词卡）、设置页细化以及可自定义并持久化的桌面快捷键。
- 新增 `docs/refactor-pages-features-layout-changes.md`，完整记录从重构到当前的全部增删改查与回退内容。

- Linux 桌面通过 `audio_service_mpris` 接入标准 MPRIS，播放/暂停、上一首/下一首、进度与元数据由统一的 `audio_service` 媒体会话提供（Linux 手测待 Spotify 桌面 UI 完成后补）。
- 新增独立的 `AudioFocusService`：用 `audio_session` 统一处理音频焦点、电话/其他应用打断、系统 duck 与耳机拔出，并区分用户主动暂停和系统暂停。

### Changed

- 结构调整：`pages` 按 Expressive/Spotify 与 desktop/mobile 收拢；`features` 承载共享业务 Provider；皮肤负责根主题与导航外观；`app_size.dart` 统一窗口断点；Expressive 与 Spotify 主题/设计 token 分离，保留旧桌面实现为历史页面而非默认入口。
- Spotify 桌面皮肤入口固定为 `MockSpotifyShell`；设置页“Mock 预览”只切换数据来源（真实 Provider / `mock_data`），不再切换两套壳；旧 `SpotifyShell` 保留但不再挂载。
- 桌面 Transfer 从三步简化 Mock 扩展为选择 → 导入中（进度/停止/继续）→ 结果（统计/未找到/待确认）；桌面设置页扩展播放/显示/导入存储/快捷键/预览分组；快捷键改为 Provider 驱动并支持录制、冲突交换、恢复默认。
- 工作区已将 `5ca7f77`、`9ad278e`、`23cbe4e` 三次全屏封面背景调整回退到 `5fcee12` 版本（`mock_shell.dart`、`spotify_cover.dart`），该回退尚未提交。
- 评估共享核心 / 跨平台 SDK 抽取后暂缓：当前只做 Flutter，不引入未使用的 Rust SDK 层；原型保留在 `feature/shared-core` 分支，主线继续使用现有 Rust 适配层 + Flutter 编排。
- 播放引擎统一为 `mpv_audio_kit`（libmpv + FFmpeg）：桌面与移动端共用 `MpvAudioBackend`，移除 `media_kit`、`just_audio` 两套后端及按平台切换逻辑。
- 系统媒体会话统一由 `audio_service` 持有；mpv 自身 `MediaSession` 保持关闭，Android Manifest 移除 `MpvMediaSessionService`，避免双前台服务与重复音频焦点。
- 均衡器改为 mpv/FFmpeg 五段 EQ（60/230/910/3600/14000 Hz），桌面端同步启用；旧设置中的增益继续按频段沿用。
- 桌面设备面板改用 mpv 的音频设备、采样参数与输出格式；`s16` / `fltp` 等 FFmpeg 格式名可直接显示位深。
- 删除自研 `linux_mpris.dart`、Noop `MediaSessionService` / `MediaIntegrationHost`，以及直接 `dbus` 依赖。
- iOS 最低版本提升到 15.0，macOS 提升到 12.0，并补齐 iOS `UIBackgroundModes: audio`。

### Removed

- 删除 `lib/pages/desktop/desktop_app.dart`、旧桌面设置页、旧 `lib/pages/mobile/settings/mobile_settings_page.dart`、`lib/design/tokens/app_breakpoints.dart`、`lib/widgets/app_update/app_update_service.dart` 等旧入口/重复文件；旧的 `lib/skins/spotify_desktop/**` 目录拆分迁移到 `lib/pages/spotify/**` 与 `lib/skins/spotify/design/**`。
- 左侧音乐库真实模式不再显示“已下载”固定项（Mock 预览保留）。

### Fixed

- 修复 Spotify Mock 桌面壳窄窗口布局溢出与多尺寸稳定性问题；修复 `materialTapTargetSize` 导致的播放器条溢出。
- 修复歌单/专辑/艺术家真实数据在 Mock 壳中的映射、封面显示、收藏/关注状态刷新、歌词平台 ID 解析与艺术家 ID 映射问题。
- 修复 Transfer 页面流程状态与导入进度展示。

- 修复桌面音量把 0..1 直接写入 mpv（实际刻度 0..100）导致音量过小的问题。
- 修复码率把 bps 当作 Kbps 显示、数值大 1000 倍的问题。
- 修复播放引擎所有 error 日志都会触发重试/切歌的问题；现在只把 `EndFileError` 视为播放失败。

### Verified

- Android 真机：划掉 App 后后台继续播放正常，自动切换下一首正常。
- 静态检查、单元测试、Linux debug 构建、Android debug 构建通过。

## [1.5.3] - 2026-12-11

### Fixed

- 修复从二级页面进入播放页面的歌曲百科后退回到一级导航时，mini播放器重复计算导致的导航栏消失问题。
- 修复关于页面 M3EList 中，各项入口无效问题，调整关于页面的列表事件分发方式，统一通过 M3EList 的 onTap 回调处理列表项点击。移除不必要的额外手势处理，使用组件原生的列表点击事件机制。

## [1.5.2] - 2026-12-06

### Added

- 网易云听歌足迹常听列表支持封面与点击播放；点击后以当前常听列表作为播放队列。

### Changed

- 网易云听歌足迹的本周 / 本月改由本机 `play_events` 统计：包含网易云原生与洛雪后备完整播放，排除试听片段；年度继续使用官方报告。
- 每周柱状图使用更鲜艳的 `primary` / `tertiary` 取色；顶部日期范围统一为“x月x日 - x月x日”。
- 听歌足迹在本地午夜自动刷新；停留在最新周期时，周日与每月 1 日自动进入新周期，历史周期不会被强制跳转。

### Fixed

- 修复在线音源 instance id 携带随机端口导致本机听歌足迹查询为空的问题。

## [1.5.1] - 2026-12-06

### Added

- 网易云搜索结果新增歌手与用户分类：展示头像、别名/签名与统计，支持进入歌手详情或用户详情；host 搜索新增 artist/user 类型映射。
- 歌单、专辑和我喜欢的音乐详情页新增分享：支持私信发送、复制链接、系统分享（微信/QQ 等）；私信收件人从关注用户中选择。
- 歌曲行支持长按复制歌曲名。
- 新增网易云粉丝页：展示粉丝数量、分段列表、搜索、下拉刷新，并支持进入用户详情。
- 新增网易云等级详情页：展示当前等级、升级进度、听歌次数/登录天数进度和当前等级权益。
- 新增网易云“听歌足迹”：本周/本月/年度切换、周期前后切换、每周柱状图与年度汇总。

### Changed

- 关注页、创建/收藏歌单页、收藏专辑页的 AppBar 搜索改为页面内搜索，自动加载当前列表全部分页后按名称/别名/签名等内容过滤。
- 我喜欢的音乐、创建/收藏歌单与收藏专辑详情页 AppBar 增加搜索，自动加载全部歌曲分页并按歌名/歌手/专辑过滤。
- 私信分享卡片改为解析嵌套 playlist/album/song 资源，显示真实封面、名称、创建者/歌手与可点击箭头；点击歌单/专辑进入详情，歌曲直接播放。
- host 私信消息解析改用 JSON Pointer 读取发送者、创建者和歌手字段，修复消息左右对齐。
- 私信历史增加时间分段：今天/昨天/日期，同日间隔显示相对时间或时刻；打开会话默认滚动到最新消息。
- 搜索分类栏改为横向滚动，左内边距随内容滑出，右边缘裁切提示可继续滑动。
- 网易云模式的统计 tab 改为听歌足迹；本地/Subsonic 模式保留原有本地播放统计。
- 听歌足迹视觉改为 M3E Expressive：大色块 Hero、大字号时长、胶囊周期导航、圆角矩形内容容器与胶囊指标。
- 听歌足迹周周期固定为周日到周六，周日 15:00 前显示上一完整周；月周期在每月 1 日显示上月完整月报。
- 最新周/月显示“数据收集中”，周报周日 15:00 后、月报次月 1 日后显示完整汇总。
- 每周图表改为 Pill Bar Chart：周日到周六、分钟纵轴、柱内 Shape、点击显示日期与时长、30 分钟分色、柱高动画与 5 分钟刷新；无数据日只显示 Shape。
- 本月听歌足迹新增日历：周日到周六七列，有听歌记录当天使用鲜艳颜色，无记录日保持中性色。
- 年度听歌足迹新增年度报告详情：支持 2017–2024 年份选择、年度歌曲、年度歌手、年度曲风、年度关键词、年度 Top 10、月度分布、四季歌曲、年度专辑、循环/深夜歌曲与新发现歌手。
- 年度歌曲行支持直接播放，年度歌手支持进入歌手详情；年度报告封面统一走 HTTPS 代理。
- 最近播放扩展为歌曲/歌单/专辑三个分类；歌单和专辑支持进入详情页。
- 媒体库“听歌时长”卡片改为进入听歌足迹；移除顶部栏的统计/听歌足迹入口。
- 播放失败统一处理：所有音源解析/打开失败自动重试一次，仍失败则跳到队列下一首；连续失败最多自动跳过 3 首后停止。
- 播放引擎错误也纳入重试流程；试听片段播完后按队列继续下一首。
- 播放页封面态重新设计：强化歌曲标题层级、放大播放控制、统一 M3E 图标、为控制区增加 tonal 面板，并在封面态收起未实现的“添加到歌单”按钮；歌词态布局保持不变。
- 将剩余 Material 圆形/线性加载指示器统一替换为 M3E Loading Indicator / Linear Progress Indicator，并统一使用 contained 外观，覆盖全屏加载、列表分页、搜索进度、登录和乐谱预览。
- 新增启动更新检查：读取 GitHub Release 最新版本与更新日志，发现新版本时弹出 M3E 对话框；下载按钮按设备 ABI 打开 APK 直链，无法匹配时打开 Release 页面；关于页同步提供“检查更新”入口。
- 设置首页改为 M3E expressive 布局：按个性化/播放/数据与账号/系统分组，入口图标使用不同形状与 tone，并显示当前主题、音源和版本摘要。
- Subsonic 服务器配置移到“音源与账号 → Subsonic 配置”下；来源管理仅保留洛雪解析源。
- 缓存管理页改为 M3E 卡片式概览：缓存占用卡片、分组图标与形状化指标图标；关于页改为品牌 Hero 卡与分组入口，并用 M3E 对话框展示源码信息。
- 关于页新增作者 LnyOtoya（头像来自 assets/header，点击打开 GitHub）与贡献者 DeepSeek V4 Flash（大肥鱼），移除底部 Made with 行。
- QQ 音乐在音源选择中禁用并标注“敬请期待”；本地媒体库仅保留歌曲/艺人/歌单/专辑，Navidrome 媒体库保留私服歌曲/艺人/歌单/专辑/已下载，两端均移除设置入口。
- 本地首页不再混合 Subsonic 内容：本地模式只读取本地库并隐藏“为你发现”，Subsonic 模式只读取私服数据；推荐数据同样按当前音源隔离。
- 抽取本地/OpenSubsonic 共享专辑详情骨架：统一封面 Hero、专辑信息、播放/随机/收藏操作、多碟曲目分组与曲目菜单；本地专辑详情改用同一结构。
- 抽取本地/OpenSubsonic 共享歌单详情骨架：统一封面 Hero、歌单信息、播放控制、简介、曲目列表与移除菜单；本地与 Subsonic 歌单页改用同一结构。
- 抽取本地/OpenSubsonic 共享艺人详情骨架：统一封面 Hero、艺人信息卡、播放/收藏、专辑网格与热门歌曲；Subsonic 艺人页同步补上热门歌曲区块。
- 抽取通用 Collection Grid/List 组件并用于本地专辑/艺人/歌单列表；列表页与网易云采用相同的 2 列卡片和分段列表样式。
- 抽取 LibraryDetailScaffold / LibraryDetailHeader，专辑、歌单、艺人详情共用标准标题栏、左侧封面、创作者/统计/简介和操作区布局。
- 详情页头部对齐网易云：左侧大封面、左对齐标题、创作者行、统计、简介卡和 52dp 封面曲目行；Subsonic 接入 owner/comment/biography，缺失字段不渲染。
- 详情页进一步复用网易云视觉：封面派生 Material You 配色、cookie4 收藏按钮、胶囊播放全部、52dp 封面曲目行；Subsonic 接入 owner/comment/biography，缺少 API 的下载/播放次数等不显示。
- 歌手详情页独立按网易云结构重写：surface 页面、156dp cookie12 封面、别名/统计 chip、前 5 首热门歌曲、横向专辑卡片、艺人百科；缺少关注/粉丝/相似艺人 API 时整块不显示。
- Subsonic 私服歌曲保留原名称，页面按网易云“我喜欢的音乐”版式重写，并改为每页 20 首懒加载；首页、媒体库、歌曲/专辑/艺人/歌单列表及详情页补齐 M3E 下拉刷新。
- 歌手详情页补回“查看全部歌曲”“查看更多”入口，并新增全部歌曲、全部专辑子页面。
- 修复从二级页返回无名 Shell 路由后底部导航栏不恢复的问题。
- 新增网易云歌曲百科页：展示基本信息、创作人员、专辑、语言、发行日期、标签和 MV 数量；从播放页“更多”菜单进入，歌词态布局不变。
- 歌曲百科接入 `/song/wiki/info`：新增简介、曲风、BPM、发行版本、影综、乐器与乐谱；曲风可进入曲风详情与歌曲列表，乐谱可进入图片预览。

### Fixed

- 固定 `material_3_expressive 1.2.3`、`material_ui 1.11.1`、`m3e_core 1.1.5`，修复依赖升级到 1.2.4 后 `emphasis/onEmphasis` API 移除导致的 Android 构建失败。
- 修复私信历史中歌单/专辑/歌曲分享显示默认封面、重复标题且无法点击的问题。
- 修复搜索页 5 个分类时 `M3ESegmentedButton` 与横向滚动容器组合触发 `semantics.parentDataDirty`、导致结果区空白的问题。
- 修复听歌足迹顶部周期使用本地日期、与接口 `durationDetails` 日期不一致的问题。
- 修复年度听歌足迹将多年 `playDuration` 相加后当成单年数据的问题。
- 修复歌曲百科命中旧缓存后只显示基础字段，新增 `/song/wiki`、曲风与乐谱接口的缓存排除并加版本参数。
- 修正年度汇总字段语义：`playNum` 显示为听歌总数（歌曲个数），`playDuration` 只显示小时数。

## [1.5.0] - 2026-12-06

### Added

- 新增网易云用户详情页：普通用户显示关注/私信、创建与收藏歌单各 5 个及查看更多；艺人/认证账号通过 accountId 反查歌手并直接复用歌手详情。
- 用户详情新增私信会话页，支持私信历史和发送文本；host 新增用户资料、用户歌单、accountId 反查艺人、私信历史与发送接口。
- 新增网易云歌手详情：歌手资料、关注状态/天数/粉丝数、热门 5 首、全部歌曲分页、专辑分类、艺人百科与相似艺人。
- host 新增歌手详情、关注统计、热门/全部歌曲、专辑、百科和相似艺人接口。
- 新增网易云关注页：收藏歌手/关注用户切换、懒加载列表、左滑取消关注与 5 秒撤销。
- host 新增关注接口：收藏歌手列表、关注/取消关注歌手、关注用户列表、关注/取消关注用户。
- 创建/收藏歌单详情增加歌单信息头与选择模式：播放全部、下载占位、全选/单选/完成、下一首播放、收藏到歌单、批量删除。
- 歌单批量“收藏到歌单”支持新建歌单、我喜欢的音乐、已有创建歌单三种目标；删除仅创建的歌单开放。
- host 新增歌单歌曲增删接口，供左滑移除与撤销使用。

### Changed

- 私信页隐藏 MiniPlayer；底部改为胶囊输入框和 M3E 圆形发送按钮，支持键盘弹出时自动上移。
- 私信消息解析嵌套 payload：区分纯文本、歌单、专辑和单曲分享，分享内容显示封面卡片并可进入歌单/专辑详情。
- 歌单/专辑详情创建者与专辑歌手补充头像并支持点击跳转；非本人歌单不再错误显示“我创建的”，改为“TA 创建的/TA 收藏的”。
- 专辑支持多歌手：host 返回完整 artists 数组，详情页叠放头像展示，点击后弹窗选择要查看的歌手。
- 歌单简介、专辑介绍详情页与对应详情页统一封面动态取色和容器布局；我喜欢的音乐创建者入口改用统一用户详情页。
- 网易云歌单/专辑详情歌曲列表改用 M3E dismissible：行高加大，右滑按当前状态显示喜欢/取消喜欢，创建的歌单左滑移除；操作后提供 5 秒撤销 snackbar，撤销后立即关闭且不重复弹出。
- “我喜欢的音乐”页监听 liked 集合变化，并失效 liked 歌单/曲目分页缓存，喜欢或取消喜欢后自动刷新列表。
- 网易云媒体库、liked、歌单/专辑详情与收藏 collection 页增加 M3E 下拉刷新：清 host 缓存、失效相关 provider，并从官方账号重新拉取最新喜欢与收藏数据。
- 网易云详情歌曲列表的封面圆角与列表行统一为 20dp。
- 网易云创建/收藏歌单详情区分身份：创建的歌单显示“我创建的”且不显示收藏按钮，空简介文案区分创建/收藏。
- 网易云创建/收藏歌单与收藏专辑页统一为 M3 Expressive collection：共享 M3ECard 两列网格、分段列表、骨架屏、空状态与错误状态；卡片标题/副标题单行、移除歌曲数量，网格/列表使用半透明 secondaryContainer 叠页面底色，降低色强；卡片高度收紧。
- 网易云媒体库入口重构：账号卡片下移，我喜欢的音乐与已下载合并为 2:1 快捷入口行；歌单/专辑保持分组；保留下载占位入口；移除底部设置入口（AppBar 设置仍在）。
- 网易云“我喜欢的音乐”使用独立个人收藏 header：封面取色、心形主视觉、左对齐大标题、账号与统计；header 不放置随机/播放控制；liked 页 AppBar 使用同色不透明背景，上滑后标题从上方滑入并逐渐显现；在线详情 scheme 统一接入主题强度/Expressive/AMOLED。

### Fixed

- 修复 album/playlist meta 旧磁盘缓存导致歌手头像与 ID 为空的问题，相关动态元数据接口不再缓存。
- 修复网易云喜欢状态与播放页不同步：详情页统一去除 `netease:` ID 前缀，liked 集合改为 AsyncNotifier 写成功后直接更新内存状态。
- 收藏专辑详情为缺少头像的后续歌手补拉 artist/detail，多头像叠放均可正常加载。
- 修复私信页将文本和歌单分享的嵌套 JSON 原文直接显示成气泡的问题。

## [1.4.2] - 2026-12-04

### Changed

- 封面取色迁移为 Rhythm 风格：128px 缩略图、透明像素处理、QuantizerCelebi 量化、中性色检测与 12 色相桶评分，并输出平均色/平均亮度。
- 全屏播放页改用封面 accent canvas；黑白封面使用中性灰，彩色背景增加 HCT tone clamp，避免纯黑/纯白页面。
- 全局主题接入 Expressive surface 重映射，并为系统色/封面色/主题样式切换增加 380ms 颜色过渡。
- 新增 AMOLED 纯黑模式与外观设置开关；封面 scheme 使用 LRU 缓存。
- 一级页面 AppBar 与导航栏统一 `surfaceContainerHigh`，无导航栏页面的 MiniPlayer 四角统一大圆角。
- 播放器展开时最外层 sheet 背景前 70% 渐显，顶部 MiniPlayer 继续按原曲线淡出。

### Fixed

- 修复进入播放页后退出状态栏图标仍为白色的问题。
- 修复队列面板继承 accent canvas 导致过暗、列表项逐项出现卡片阴影的问题。
- 修复播放页顶部来源区与封面拉伸问题，封面改为等比正方形。

## [1.4.1] - 2026-12-01

### Changed

- 更新 Android Adaptive Icon，采用新版彩色启动图标设计。
- 新增 Android Monochrome 图层，支持 Android 主题图标。

## [1.4.0] - 2026-12-01

### Added

- 在线收藏支持网易云歌曲、歌单和专辑，以及 OpenSubsonic 歌曲；可读取远端收藏状态并收藏或取消收藏。

## [1.3.0] - 2026-12-01

### Added

- 网易云歌词接口接入翻译与罗马音；歌词页新增显示模式设置，可选仅原词、仅翻译及三种双行组合，默认原词 + 翻译。
- 网易云模式的「最近播放」页面接入账号最近播放歌曲接口，支持刷新与直接播放；其他音源页面不混入网易云记录。
- 网易云原生全曲播放达到统计阈值后，自动提交最近播放与听歌统计；试听片段及 LX 后备不提交。

### Fixed

- Android 媒体通知按当前曲目来源加载封面，并在曲目或时长变化后刷新媒体信息；在线封面继续使用 HTTPS。
- 修复音频焦点中断期间用户手动暂停后，中断结束仍意外恢复播放的问题；中断期间显式播放仍保留恢复意图。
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
