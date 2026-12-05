# Changelog

## [1.4.2] - 2026-12-04

### Changed

- 封面取色迁移为 Rhythm 风格：128px 缩略图、透明像素处理、QuantizerCelebi 量化、中性色检测与 12 色相桶评分，并输出平均色/平均亮度。
iu- 全屏播放页改用封面 accent canvas；黑白封面使用中性灰，彩色背景增加 HCT tone clamp，避免纯黑/纯白页面。
- 全局主题接入 Expressive surface 重映射，并为系统色/封面色/主题样式切换增加 380ms 颜色过渡。
- 新增 AMOLED 纯黑模式与外观设置开关；封面 scheme 使用 LRU 缓存。
- 一级页面 AppBar 与导航栏统一 `surfaceContainerHigh`，无导航栏页面的 MiniPlayer 四角统一大圆角。
- 播放器展开时最外层 sheet 背景前 70% 渐显，顶部 MiniPlayer 继续按原曲线淡出。

### Fixed

- 修复进入播放页后退出状态栏图标仍为白色的问题。
- 修复队列面板继承 accent canvas 导致过暗、列表项逐项出现卡片阴影的问题。
- 修复播放页顶部来源区与封面拉伸问题，封面改为等比正方形。

## [Unreleased]

- 新增网易云歌手详情：歌手资料、关注状态/天数/粉丝数、热门 5 首、全部歌曲分页、专辑分类、艺人百科与相似艺人。
- host 新增歌手详情、关注统计、热门/全部歌曲、专辑、百科和相似艺人接口。

- 新增网易云关注页：收藏歌手/关注用户切换、懒加载列表、左滑取消关注与 5 秒撤销。

- 网易云 host 新增关注接口：收藏歌手列表、关注/取消关注歌手、关注用户列表、关注/取消关注用户。

- 创建/收藏歌单详情增加歌单信息头与选择模式：播放全部、下载占位、全选/单选/完成、下一首播放、收藏到歌单、批量删除。
- 歌单批量“收藏到歌单”支持新建歌单、我喜欢的音乐、已有创建歌单三种目标；删除仅创建的歌单开放。

- 网易云歌单/专辑详情歌曲列表改用 M3E dismissible：行高加大，右滑按当前状态显示喜欢/取消喜欢，创建的歌单左滑移除；操作后提供 5 秒撤销 snackbar，撤销后立即关闭且不重复弹出。
- 修复网易云喜欢状态与播放页不同步：详情页统一去除 `netease:` ID 前缀，liked 集合改为 AsyncNotifier 写成功后直接更新内存状态。
- “我喜欢的音乐”页监听 liked 集合变化，并失效 liked 歌单/曲目分页缓存，喜欢或取消喜欢后自动刷新列表。
- 网易云媒体库、liked、歌单/专辑详情与收藏 collection 页增加 M3E 下拉刷新：清 host 缓存、失效相关 provider，并从官方账号重新拉取最新喜欢与收藏数据。
- 网易云详情歌曲列表的封面圆角与列表行统一为 20dp。
- 网易云创建/收藏歌单详情区分身份：创建的歌单显示“我创建的”且不显示收藏按钮，空简介文案区分创建/收藏。
- 网易云 host 新增歌单歌曲增删接口，供左滑移除与撤销使用。

- 网易云创建/收藏歌单与收藏专辑页统一为 M3 Expressive collection：共享 M3ECard 两列网格、分段列表、骨架屏、空状态与错误状态；卡片标题/副标题单行、移除歌曲数量，网格/列表使用半透明 secondaryContainer 叠页面底色，降低色强；卡片高度收紧。

- 网易云媒体库入口重构：账号卡片下移，我喜欢的音乐与已下载合并为 2:1 快捷入口行；歌单/专辑保持分组；保留下载占位入口；移除底部设置入口（AppBar 设置仍在）。
- 网易云“我喜欢的音乐”使用独立个人收藏 header：封面取色、心形主视觉、左对齐大标题、账号与统计；header 不放置随机/播放控制；liked 页 AppBar 使用同色不透明背景，上滑后标题从上方滑入并逐渐显现；在线详情 scheme 统一接入主题强度/Expressive/AMOLED。

### Added

- 移动端 MiniPlayer 改为 80dp 播放器 shelf：新增顶部 grabber、2dp 进度线，保留封面、标题/歌手与传输控制；点击或上拉打开全屏播放页。
- MiniPlayer 播放/暂停按钮恢复播放态 shape 自转：cookie 形状 8 秒一圈，内部 icon 保持正向；暂停时停止自转并 morph 回圆形，减少动画时保持静止。
- MiniPlayer 上拉改为 top-anchored 整页上移：shelf 作为页面头部跟手向上，松手吸附到 mini 或全屏；系统返回和播放页现有全屏退出按钮可回到 mini。
- MiniPlayer 展开改为 M3E spatial spring，页面顶部圆角随进度从 24dp morph 到 0；收起使用更快的 spatial spring，并支持系统减少动画。
- 播放器 sheet 顶边跟手上移，底边在拖动前 30% 内快速下移覆盖导航栏；Shell 同步裁剪导航栏可见高度，避免其位于 Navigator 之上遮挡播放页。
- MiniPlayer 头部从拖动开始逐渐淡出，0.88 时完全透明；全屏内容 0.30 开始淡入，0.50 到 30%，1.00 到 100%，后半段持续渐显，外层 sheet 使用封面派生取色。
- 新增播放器队列第三 detent，队列按钮打开、下拉关闭；系统返回优先关闭队列。
- 队列列表使用 `M3EReorderableDismissibleList`：左滑仅从队列移除，右滑移至下一首播放，长按拖动排序；删除当前项后自动播放下一首。
- 队列头部简化为放大的“播放队列”标题并下移，移除歌曲数 chip、右侧随机/重复按钮组与关闭按钮；关闭通过下拉、遮罩或系统返回完成。
- 新增全局颜色来源：系统颜色 / 当前封面取色；封面取色不可用时回退系统配色。
- 新增主题强度：标准 / 中等 / 鲜艳，分别映射到 contrast level 与 chroma multiplier，并同步应用到全局主题和播放页封面 scope。
- 全屏播放页采用封面 accent canvas：背景使用封面 primary，前景使用 onPrimary，surface/control 角色重映射以保持对比度；MiniPlayer 仍使用普通封面 scheme。
- 队列面板使用独立的普通封面 scheme + `surfaceContainerLow` 浅色背景，不再继承全屏 accent canvas；列表与标题保持普通 surface 对比度。
- 队列列表项改用 `M3EListItem` embedded scope，移除 standalone row surface 带来的逐项卡片阴影；只保留 Dismissible 卡片本身。
- 播放页移除顶部“正在播放 / 播放来源”区域，释放的空间直接给封面与歌词主区域；页面顶部不再显示来源文本。
- 播放页封面改为在可用宽高内取正方形边长，M3E shape 与图片等比缩放，不再因主区域变高而拉伸。
- 修复进入播放页后退出状态栏图标仍为白色：根主题重新声明系统 UI overlay，播放器按 accent 背景显式设置状态栏/导航栏图标明暗。
- 封面取色迁移为 Rhythm 风格：128px 缩略图、透明像素处理、QuantizerCelebi 量化、中性色检测、12 色相桶评分，并输出平均色/平均亮度。
- 修复黑白/灰阶封面导致播放页纯黑或纯白：monochrome 封面改用固定中性灰 accent canvas；彩色封面背景增加 HCT tone clamp。
- 全局主题接入 Rhythm 风格 Expressive surface 重映射：浅色 `surface=surfaceContainerLow`、`surfaceContainerLowest/Container=white`，深色 `surface=surfaceContainerLowest`；播放页普通封面 scheme 同步。
- 全局主题与播放页封面 accent 配色增加 380ms 平滑过渡：切换颜色来源/主题模式/切歌时不再瞬间跳色。
- 增加封面 scheme LRU 缓存（封面色 + brightness + 调色板 + 强度），避免播放页重建时重复生成 MCU 色板。
- 新增 AMOLED 纯黑模式与设置开关：深色主题下 surface/容器使用纯黑与深灰层级；全局封面色 scheme 复用 LRU 缓存。
- 一级页 AppBar（首页/音乐库/搜索）与底部导航栏统一使用 `surfaceContainerLow`，避免 expressive 重映射后出现纯白顶栏。
- 一级 AppBar 与导航栏统一使用稍深的 `surfaceContainerHigh`，与页面 `surfaceContainerLow` 拉开层级。
- 无导航栏的二级/详情页中，MiniPlayer 四角统一使用大圆角；有导航栏时保留上方大圆角、下方小圆角。
- 展开播放器时最外层 sheet 背景在前 70% 从透明渐到不透明（easeInOutCubic），避免一开始突然出现整块不透明底色。
- `MaterialYouColorScheme` 支持 chroma multiplier，封面 seed 会自动选择 Monochrome / Vibrant / TonalSpot 风格。
- MiniPlayer 与全屏播放页共用 `coverShapeProvider`；封面作为全屏页的一部分随页面上移，移除独立共享封面层。
- 全屏播放页内容区支持下拉收起：底部控制区保留原有手势，其余区域拖动跟手收起，松手吸附回 mini；不改变播放页与歌词页视觉。
- 移动端底栏支持重复点击当前 tab：首页 / 媒体库回到顶部，搜索聚焦搜索框。
- 网易云首页今日推荐右侧新增「全部」入口，可进入每日推荐详情页。
- 网易云首页分区补齐副标题：今日推荐「您可能会喜欢的歌曲」、私人 FM「选择不同模式的电台」、个性化推荐「猜您可能会喜欢的歌单」、排行榜「当前 top 歌曲」。
- 网易云首页分区标题统一使用主题 `primary` 色，副标题使用中性 `onSurfaceVariant` 色。
- 私人 FM 新增「场景」模式：按钮组切换为默认 / 熟悉 / 探索 / 场景；点击场景打开 bottom sheet，可选 42 个场景，选择后以 `SCENE_RCMD` + `submode` 请求。
- 今日推荐详情页支持“收藏为歌单”：点击收藏后输入歌单名（默认 `今日推荐YYYY-MM-DD`），通过网易云创建远程歌单并批量加入当日推荐歌曲。
- 首页各分区右侧「全部」按钮统一为与「换一批」一致的 tonal 圆角按钮。
- 首页下拉刷新改用 `m3e_core` 的 `M3EPullToRefreshIndicator`，使用主题容器色与主色指示器。
- 为你推荐引文卡从 `errorContainer` 改为 `tertiaryContainer` / `onTertiaryContainer`，避免错误语义并跟随 Material You 种子色。

### Changed

- 移动端底栏改用 `material_3_expressive` 的 `M3ENavigationBar`，一级目的地统一为首页 / 搜索 / 媒体库；所有模式结构一致，本地模式补齐首页。
- 搜索改为 Shell 一级目的地，不再 push 搜索页面；搜索结果仍为二级路由，底栏只在一级页面显示。
- 底栏不再随滚动隐藏；键盘打开时底栏与 MiniPlayer 一起隐藏，搜索返回先收键盘再回到上一个一级 tab。
- 网易云移动端首页重设计：固定为今日推荐 → 推荐歌单 → 私人 FM → 雷达歌单 → 为你推荐 → 个性化推荐 → 排行榜。
- 今日推荐改为 3×3 横滑网格，首格为随机播放入口，其余封面底部叠加歌名。
- 私人 FM 重做：标题外置；默认 / 熟悉 / 探索模式按钮组；封面、歌名、歌手 - 专辑、当前 / 总时长、只读 wavy / line 进度、播放 / 暂停与下一首。
- 雷达歌单改为与推荐歌单一致的横向卡片行。
- 心动模式与相似歌曲合并为「为你推荐」，通过顶部按钮组切换，共用当前歌曲种子；心动模式使用 `onlineIntelligence`，相似歌曲使用 `onlineSimilarSongs`。
- 今日推荐详情页复用媒体库在线歌单详情的 `OnlineTracksScaffold` 与 `AppPageBar.detail`，统一大封面、歌曲列表与播放控制样式。
- 推荐歌单 / 雷达歌单 / 个性化推荐的聚合详情页改用媒体库创建/收藏歌单集合页样式和 `AppPageBar.subpage`，支持网格 / 列表切换。

### Removed

- 移除网易云首页六卡快捷入口、动态剩余 block 轮播、旧雷达大卡 Carousel 及相关死代码。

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
