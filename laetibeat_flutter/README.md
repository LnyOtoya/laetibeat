# Laetibeat Flutter 客户端

Laetibeat 的 Flutter 前端，当前支持 Android 与 Linux；桌面和移动端共用数据、播放与在线音源层。

## 目录

```text
lib/app/          启动装配、AppMode、主题与皮肤选择
lib/pages/mobile/ 移动端 Shell、首页、媒体库、搜索、设置、播放器
lib/pages/desktop/桌面端入口与页面
lib/widgets/      两端共享的 provider、播放、设置与展示组件
lib/design/       设计 token 与基础组件
lib/core/         平台能力、播放代理与 audio_service 集成
lib/src/rust/     flutter_rust_bridge 生成绑定（不要手改）
rust_builder/     FRB 构建封装
```

## 开发

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d linux
flutter build apk --debug --target-platform android-arm64
```

当前版本：`1.5.3+1005003`。发布与版本号规则见 `../docs/release-checklist.md`。

## 相关文档

- `../ARCHITECTURE.md`：整体架构
- `lib/ARCHITECTURE.md`：前端结构、共享层与依赖规则
- `../docs/mode-pages.md`：各音源模式的导航与页面矩阵
- `../docs/native-modes-migration.md`：Rust sidecar 与模式设计
- `../docs/spotify-desktop-skin.md`：Spotify 桌面皮肤架构与数据接入
- `../CHANGELOG.md`：版本说明
