# Watchtower

Watchtower 是一个给 AI 编程工作流用的 macOS 菜单栏监督器。它会把本机 OpenCode / Sisyphus 会话整理成一个清晰的面板：哪些会话还在动、哪些可能卡住、哪个主会话需要你看一眼，都尽量用自然的中文说明白。

这个项目的目标不是做一个“万能远程控制器”。Watchtower 更像一个坐在菜单栏里的控制塔：它负责观察、提醒、整理证据，并在安全边界内给你可复制的恢复命令；真正会改动会话状态的动作，仍然需要你明确确认。

## 现在能做什么

- 常驻 macOS 菜单栏，点击后展开 Watchtower 面板。
- 读取本机 OpenCode、Sisyphus、tmux 和进程线索，推断会话状态。
- 用中文展示会话名称、项目、角色、状态、最后活动时间、当前计划/任务和终端来源。
- 对疑似卡住或需要人工处理的会话给出解释和下一步操作。
- 优先识别 tmux；如果无法可靠切换终端，会给出可复制的恢复命令和手动打开提示。
- 提供设置界面，支持项目范围、别名、终端策略、通知、审计保留等配置。
- 本地写入脱敏审计日志，不记录完整 prompt、工具参数、密钥、cookie 或私钥。

## 安全边界

Watchtower 的第一阶段非常保守：

- 不执行任意 shell 命令。
- 不自动 `git commit`、`git push`、`git reset` 或 `git rebase`。
- 不写入 OpenCode 数据库、会话文件或 Sisyphus 运行状态。
- 不默认启动 LAN Web 控制台，也不打开监听端口。
- 不自动杀死主会话进程。
- 不读取或展示 `.env`、SSH key、token、cookie、数据库密码等敏感内容。

换句话说，它可以帮你看清现场，也可以把安全的恢复命令准备好，但不会背着你接管系统。

## 系统要求

- macOS 14 或更高版本。
- Apple Silicon Mac，当前构建目标是 `arm64`。
- Xcode 15+ 或可用的完整 Xcode 工具链。

## 构建

```bash
swift test --package-path packages/WatchtowerCore

xcodebuild \
  -project apps/macos/Watchtower.xcodeproj \
  -scheme Watchtower \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath .sisyphus/derivedData/watchtower \
  build
```

构建成功后，应用会出现在：

```text
.sisyphus/derivedData/watchtower/Build/Products/Debug/Watchtower.app
```

## 安装

```bash
./scripts/install-watchtower.sh .sisyphus/derivedData/watchtower/Build/Products/Debug/Watchtower.app
```

脚本会检查应用名和二进制架构，然后把 `Watchtower.app` 安装到 `/Applications`。如果权限不足，它会用中文给出下一步提示。

## 本地验证

项目里保留了一组确定性的 smoke 命令，方便在改动 UI 或安全策略后快速确认没有退化：

```bash
scripts/smoke-watchtower-ui.sh launch-popover
scripts/smoke-watchtower-ui.sh session-card
scripts/smoke-watchtower-ui.sh unknown-terminal-fallback
scripts/smoke-watchtower-ui.sh degraded-state
scripts/smoke-watchtower-ui.sh settings-persist
scripts/smoke-watchtower-ui.sh parent-recovery-gated
scripts/smoke-watchtower-ui.sh visible-terminal-audit
scripts/smoke-watchtower-ui.sh product-smoke
```

如果你只想跑核心逻辑测试：

```bash
swift test --package-path packages/WatchtowerCore
```

## 目录结构

```text
apps/macos/Watchtower/              # macOS 菜单栏应用
packages/WatchtowerCore/            # 会话模型、解析、状态机、设置、审计和命令策略
scripts/install-watchtower.sh       # 本地安装脚本
scripts/smoke-watchtower-ui.sh      # smoke 验证脚本
WATCHTOWER_PRODUCT_BRIEF.md         # 产品与架构简报
```

## 运行时数据来源

Watchtower 会优先使用本机只读数据源：

- OpenCode 本地 metadata / SQLite 数据库候选路径。
- 当前项目下的 `.sisyphus/boulder.json`、计划和 evidence 文件名。
- tmux pane / process / terminal hint 线索。
- 用户在设置里保存的项目白名单、忽略列表和别名。

为了测试或演示，也可以显式启用 fixture：

```bash
WATCHTOWER_USE_FIXTURES=1 open .sisyphus/derivedData/watchtower/Build/Products/Debug/Watchtower.app
```

fixture 不会在普通启动时自动使用。

## 当前状态

Watchtower MVP 已完成一轮端到端验收：核心测试、Xcode 构建、安装脚本、菜单栏弹窗、设置持久化、终端 fallback、父会话恢复 gating、审计脱敏和范围安全检查都已经通过。

## License

MIT
