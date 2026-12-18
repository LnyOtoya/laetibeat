# 桌面端 Shell 设计

> 最后更新：2026-12-18
> 状态：Expressive 桌面 Shell 位于 `lib/pages/expressive/desktop/`；Spotify 桌面端已统一为 `MockSpotifyShell`（见 `docs/spotify-desktop-skin.md`）。本文档中的 `lib/pages/desktop/` 为旧路径，对应文件已迁入 `lib/pages/expressive/desktop/`。

## 1. 目标

桌面端定位为**播放优先**的桌面音乐播放器：

- 播放页、队列和播放控制始终容易访问；
- 中间内容区用于浏览当前模式的首页、搜索和音乐库；
- 不使用 `M3ENavigationRail`，改用自定义可折叠侧栏；
- 模式之间严格隔离，不混合本地与在线数据；
- 先完成网易云模式，再迁移本地与 Subsonic；
- 桌面 Shell 与业务状态分离，为第二套皮肤保留空间。

## 2. 总体布局

```text
┌──────────────────────────────────────────────────────────┐
│ 顶部栏：侧栏开关 / 返回导航 / 设置 / 播放器开关 / 窗口控制 │
├────────────┬────────────────────────────┬────────────────┤
│ 左侧栏     │ 中间内容区                 │ 右侧播放器 Dock│
│ 可显示隐藏 │ 自适应剩余宽度             │ 可显示隐藏     │
│ 可拖拽调宽 │                            │ 可拖拽调宽     │
├────────────┴────────────────────────────┴────────────────┤
│ 底部 MiniPlayer：仅右侧播放器隐藏且存在播放内容时显示     │
└──────────────────────────────────────────────────────────┘
```

区域之间使用 1px 分隔线和不同 surface 色阶区分，不使用“每个区域都是圆角卡片”的布局。

## 3. 侧栏

### 3.1 网易云模式

```text
首页
搜索
音乐库

最近播放
关注的艺术家
收藏的专辑

我喜欢的音乐
创建的歌单
```

- 「播放列表」组只包含「我喜欢的音乐」和「创建的歌单」；
- 不提供独立的「播放队列」侧栏项；队列在右侧播放页内部打开；
- 侧栏项由 `AppMode` 生成，不能在页面里写死。

### 3.2 本地 / Subsonic / QQ

Phase 1 只保留一级导航：

```text
首页
搜索
音乐库
```

后续按各模式能力逐步补充最近播放、收藏和播放列表。不能把本地与在线内容合并显示。

### 3.3 显示规则

- 左侧栏默认隐藏，点击顶部栏按钮显示；
- 显示状态和宽度持久化；
- 拖拽宽度小于最小宽度时自动隐藏；
- 再次显示时恢复上次宽度。

## 4. 右侧播放器 Dock

- 复用移动端播放页 `MobilePlaybackPage`，增加 `embedded` 模式；
- `embedded` 模式不创建外层 `Scaffold` / `SafeArea`，只输出播放面板；
- 播放面板的队列使用面板内部浮层，不另建桌面队列目的地；
- 右侧 Dock 默认隐藏；
- 宽度较窄时使用 `PlaybackPanel` 的紧凑布局；
- 拖拽宽度小于最小宽度时自动隐藏。

## 5. 底部 MiniPlayer

- 只在右侧播放器 Dock 隐藏且存在播放内容时显示；
- 视觉复用 `MiniPlayerShelf`；
- 不复用移动端的 `MiniPlayer` 手势、`PlayerSurfaceController` 和移动端 Navigator；
- 点击底部 MiniPlayer 重新展开右侧播放器 Dock；
- 桌面端隐藏移动端的 grabber。

## 6. 尺寸与拖拽

### 左侧栏

| 项目 | 数值 |
|---|---|
| 默认宽度 | 260 |
| 最小宽度 | 200 |
| 最大宽度 | 360 |

### 右侧播放器 Dock

| 项目 | 数值 |
|---|---|
| 默认宽度 | 380 |
| 最小宽度 | 320 |
| 最大宽度 | 560 |

### 中间内容

- 最小宽度：480；
- 占据剩余空间；
- 内容内部使用 `LayoutBuilder` / `AppSizeClass` 调整网格列数和信息密度。

### 窄窗口收敛

- 侧栏与播放器 Dock 不能同时放下时，按“播放优先”先收起侧栏；
- 播放器 Dock 单独也放不下时收起 Dock，由底部 MiniPlayer 接管播放控制；
- 两者都放不下时，内容区占满窗口；
- 标题栏按钮反映实际显示状态；窄窗口下点击被收起的侧栏按钮会让 Dock 让位；
- 用户原来的显隐偏好保留，窗口恢复宽度后自动按偏好重新显示。

### 拖拽手柄

- 8px 命中区域；
- 1px 可见分隔线；
- hover 高亮；
- 鼠标指针 `resizeLeftRight`；
- 双击恢复默认宽度；
- 拖拽时直接更新宽度，不使用动画；
- 显示 / 隐藏时使用短动画，并尊重减少动态效果设置。

## 7. 状态与持久化

桌面 Shell 状态：

```text
DesktopShellState
  sidebarVisible
  sidebarWidth
  playbackDockVisible
  playbackDockWidth
  destination
```

持久化键：

```text
desktop.sidebar.visible
desktop.sidebar.width
desktop.dock.visible
desktop.dock.width
```

模式切换时：

- 侧栏项按新 `AppMode` 重新生成；
- 当前目的地不可用时回到该模式的默认首页；
- 左右栏显隐和宽度保留。

## 8. 目录规划

```text
lib/pages/expressive/desktop/
  desktop_app.dart                 # 桌面 Shell 入口
  desktop_navigation.dart          # 目的地、侧栏分组、模式映射
  desktop_title_bar.dart           # 顶部栏
  shell/
    desktop_shell_controller.dart  # 显隐、宽度、目的地状态
    desktop_sidebar.dart           # 自定义分组侧栏
    desktop_resize_handle.dart     # 拖拽分隔条
    desktop_playback_dock.dart     # 右侧播放器 Dock
    desktop_mini_player.dart       # 桌面底部 MiniPlayer
    desktop_placeholder_page.dart  # 未接入模式的占位内容
  settings/                        # 设置页
  player/                          # 已有桌面播放相关组件
```

## 9. 实施阶段

### Phase 1：Shell 骨架

- 顶部栏；
- 左侧栏；
- 中间内容路由；
- 右侧播放器 Dock；
- 底部 MiniPlayer；
- 可拖拽调宽；
- Linux 使用 Flutter 自绘顶部栏，GTK 原生装饰关闭；
- 网易云模式占位页；
- 本地 / Subsonic 保持现有桌面页面能力。

### Phase 2：网易云内容

- 首页；
- 搜索；
- 音乐库；
- 最近播放；
- 关注的艺术家；
- 收藏的专辑；
- 我喜欢的音乐；
- 创建的歌单。

当前进度：

- 首页已接入今日推荐、首页推荐区块、歌单 / 专辑详情和播放；
- 搜索已接入单曲 / 歌单 / 专辑 / 艺术家分类、最近搜索与直接播放；
- 音乐库已接入个人资料、我的收藏入口、创建 / 收藏歌单与收藏专辑集合；
- 桌面设置已对齐移动端分类，新增音源与账号、播放器与音频、储存页面；QQ 音乐暂缓接入。
- 最近播放、关注艺术家与艺术家详情已接入桌面端。
- 内容区已使用嵌套 `Navigator`，详情页不会覆盖左侧栏和右侧播放器 Dock；
- 在线封面加载已抽到共享 `lib/widgets/online_cover.dart`。

### Phase 3：本地 / Subsonic 迁移

- 复用桌面 Shell；
- 增加模式内容适配层；
- 按模式补侧栏项和详情导航。

### Phase 4：桌面专属能力

- 键盘快捷键；
- 右键菜单；
- 拖放；
- 窗口状态恢复；
- MPRIS / 系统媒体会话（已完成：统一走 `audio_service` + `audio_service_mpris`，桌面 UI 完成后手测）
- 第二套皮肤桌面 Shell。

## 10. 约束

- 桌面 UI 不直接判断 `TargetPlatform`；
- 业务数据继续使用共享 Provider；
- 模式之间不混合数据；
- 不移动已发布的版本 tag；
- 不在未确认情况下执行安装、卸载或发布操作。
