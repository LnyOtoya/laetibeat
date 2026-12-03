# Release Checklist

> 最近发布：`1.4.1`（2026-12-01）；下一次发版时把下文示例替换为目标版本。
> 当前基线：`main` 稳定线；CI 与 Release workflow 已在 `v1.0.0`–`v1.4.1` 上通过。
> 版本策略：tag `vMAJOR.MINOR.PATCH`；`pubspec` 使用 `X.Y.Z+VERSION_CODE`。
> `versionCode = MAJOR * 1000000 + MINOR * 1000 + PATCH`。
> split APK 会在 base versionCode 上叠加 ABI offset：armv7 `+1000`、arm64 `+2000`、x86_64 `+4000`。
> 当前只发布 Android split APK；在线音源 sidecar 仅 Android / Linux 内置，iOS 不在发布范围。

## 1. 发版前

- [ ] 分支为 `main`，本地与 `origin/main` 一致
- [ ] CI 的 `test` / `host` job 均通过
- [ ] 工作区干净
- [ ] `laetibeat_flutter/pubspec.yaml` 版本与目标 tag 一致
- [ ] `CHANGELOG.md` 有非空 `## [版本] - YYYY-MM-DD` 段落
- [ ] `THIRD_PARTY_NOTICES.md`、`laetibeat_qq_host/LICENSE`、`laetibeat_netease_host/LICENSE`、`laetibeat_netease_host/LICENSE-WTFPL` 存在
- [ ] 本地 `android/key.properties` 指向正确 keystore
- [ ] GitHub Secrets 已配置：
  - `ANDROID_KEYSTORE_BASE64`
  - `ANDROID_KEYSTORE_PASSWORD`
  - `ANDROID_KEY_ALIAS`
  - `ANDROID_KEY_PASSWORD`

版本号修改示例（`1.4.2`）：

```yaml
# laetibeat_flutter/pubspec.yaml
version: 1.4.2+1004002
```

```markdown
## [1.4.2] - YYYY-MM-DD
```

## 2. 本地预检

```bash
export PATH="$HOME/Development/flutter/bin:$PATH"
scripts/release_preflight.sh v1.4.2 --build
```

脚本会检查：

- pubspec 版本 / versionCode 与 tag 一致
- CHANGELOG 段落存在且非空
- QQ / 网易云 host 许可证与通知文件存在
- 工作区干净（可用 `--allow-dirty` 临时跳过）
- `flutter analyze` / `flutter test`
- `cargo test --workspace`
- release split APK：
  - 三个 ABI 均包含 `liblaetibeat_qq_host.so` 与 `liblaetibeat_netease_host.so`
  - `extractNativeLibs=true`
  - `versionName` / `versionCode` 正确
  - `apksigner verify` 通过

> 注意：`--allow-dirty` 仅用于本地调试；正式发版必须从干净的 commit 运行。

## 3. 真机冒烟

- [ ] 安装 `app-arm64-v8a-release.apk`
- [ ] 按当前 `app.mode` 启动对应后端：
  - 本地：不启动 sidecar
  - Subsonic：连接已配置的服务器
  - QQ / 网易云：对应 sidecar 启动并健康检查通过
- [ ] 当前模式搜索可用；QQ / 网易云分别验证在线搜索
- [ ] 播放一首歌；按 Home 后继续播放
- [ ] 切换音源模式：先暂停，旧 sidecar 停止，Cookie / Credential 保留；切回后可恢复
- [ ] 网易云收藏、最近播放、歌词（原词 / 翻译 / 罗马音）可用
- [ ] 设置 → 音源与账号：当前模式状态正确；账号登录 / 退出可用
- [ ] 设置 → 关于 → 在线音源源码可打开
- [ ] 从上一版本覆盖安装，数据与 Cookie 保留
- [ ] `adb shell am force-stop <包名>` 后无残留 host 进程

## 4. 打 Tag 并发布

```bash
git tag -a v1.4.2 -m "Laetibeat 1.4.2"
git push origin v1.4.2
```

Release workflow 会：

- 校验 tag、pubspec 版本与 CHANGELOG
- 运行 Flutter / Rust 测试
- 通过 Gradle 构建两个 Rust host，并打包 split APK（arm64-v8a / armeabi-v7a / x86_64）
- 上传 APK、SHA256SUMS、MIT / GPL / WTFPL 许可证与 `THIRD_PARTY_NOTICES.md`
- 创建 GitHub Release

当前 Release 资产为 9 个：3 个 APK、4 个许可证 / 通知文件、1 个 `SHA256SUMS.txt`。

也可以用 `workflow_dispatch` 指定已存在的 tag。

## 5. 发布后

- [ ] Release 页面 assets 完整
- [ ] 三个 APK 都能从 GitHub Release 下载安装
- [ ] `SHA256SUMS.txt` 与文件一致
- [ ] Release notes 与 CHANGELOG 一致
- [ ] 覆盖安装 / 更新检查路径正常
- [ ] 记录发布链接与已知问题

## 6. 回滚

```bash
# 删除远端 tag（仅在发布内容有严重问题时；需要明确确认）
git push origin :refs/tags/v1.4.2
git tag -d v1.4.2
```

然后：

- 重新打一个修复版本 tag；不要复用已发布的版本号
- 在 Release 页面标记旧版本为 pre-release 或删除
- 记录 Android versionCode 不能回退的兼容性影响

## 7. 当前已知事项

- QQ host 以 GPL-3.0-only 分发；网易云 host 代码 MIT、依赖 `ncm-api-rs` WTFPL；源码入口见关于页与 `THIRD_PARTY_NOTICES.md`
- QQ 部分 VIP / 版权歌曲直链可能失败；可开启洛雪后备或登录 QQ
- 在线收藏当前支持网易云歌曲 / 歌单 / 专辑与 OpenSubsonic 歌曲；QQ 在线收藏尚未接入
- sidecar 仅支持 Android / Linux；iOS 尚未支持
- `main` 不包含远程 host 模式；go-music-api 远程模式只存在于 `gomusic` 历史分支
