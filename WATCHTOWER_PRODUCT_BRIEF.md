# Watchtower 产品与架构简报

> 这份文档用于交给 **Prometheus - Plan Builder** 读取，并生成从 0 到 1 的执行计划。目标交付物不是概念验证，而是在这台 M2 Mac 上安装好一个可日常使用的 macOS 应用，能够发现当前 OpenCode / Sisyphus 工作会话，并以清晰、稳定、中文友好的界面展示和监督它们。

## 1. 产品一句话

**Watchtower 是一个面向 AI 编程工作流的 macOS 常驻监督器：它像控制塔一样展示当前活跃会话、识别卡住的主/子会话，并在安全规则内帮助用户诊断、恢复或接管工作。**

它应该看起来像一个认真打磨过的开发者工具，而不是脚本面板。默认语言为中文，文案要自然、简洁、有操作感，不能像生硬机翻。

## 2. 当前用户目标

用户希望完成的第一阶段交付是：

- 在当前设备上安装并运行一个名为 **Watchtower** 的 macOS 应用。
- 设备是 Apple Silicon M2，不需要兼容 Intel Mac。
- 应用常驻菜单栏或刘海附近，空闲时收敛，点击或悬停时展开。
- 能拿到当前工作中的 OpenCode / Sisyphus 会话信息并展示出来。
- 基础会话列表必须能看到“目前启动的会话名字”，而不是只显示 session id。
- 可以点击会话切换到对应主会话终端；如果不能可靠切换，要给出清楚的原因和可复制恢复命令。
- 提供设置界面，关键行为必须可配置。
- 支持 dark mode，整体偏极客风格，但要有产品感、层级感和可读性。
- 为达成目标所需的 macOS 权限，用户愿意放行。

## 3. 非目标与边界

第一阶段不要做成“万能远程控制器”。以下内容不是 MVP：

- 不默认开放局域网 Web 控制台。
- 不执行任意 shell 命令。
- 不自动 git commit / push / reset / rebase。
- 不读取或展示 `.env`、SSH key、token、cookie、数据库密码等敏感内容。
- 不默认杀死主会话进程。
- 不同时运行两个 agent 写入同一个 `session_id`。
- 不做跨机器同步。
- 不做复杂插件系统。
- 不要求兼容 Intel Mac。

## 4. MVP 必须交付

### 4.1 macOS 应用

- 名称：`Watchtower`
- 平台：macOS Apple Silicon，优先 M2。
- 构建目标：`arm64`。
- 推荐技术：SwiftUI + AppKit。
- 可选后台 helper：Node/TypeScript，仅在复用 OpenCode / Sisyphus 解析逻辑明显更高效时使用。
- 不优先使用 Electron，除非 Prometheus 论证其收益大于常驻资源成本。
- 交付形式：可双击运行的 `Watchtower.app`，最好能安装到 `/Applications` 或提供明确安装脚本。

### 4.2 菜单栏 / 刘海附近入口

- 默认常驻在菜单栏。
- 可以做一个 notch-adjacent 的浮层视觉，但不要依赖私有 macOS notch API。
- 空闲时只展示小图标和状态点。
- 点击后展开主面板。
- 状态点表达：
  - 绿色：全部正常。
  - 黄色：有疑似卡住或需要关注。
  - 红色：有 stale / failed / 需要人工处理。
  - 蓝色：正在恢复或诊断。

### 4.3 会话列表

会话列表是第一阶段的核心。每个会话卡片至少展示：

- 会话名称。
- 项目名。
- 角色：主会话 / 子会话 / 恢复诊断会话。
- 状态：运行中 / 空闲 / 疑似卡住 / 已卡住 / 等待确认 / 正在恢复 / 已完成。
- 最后活动时间。
- 当前计划名，如果存在 `.sisyphus/boulder.json`。
- 当前任务名，如果能从 Boulder / todo / transcript 推断。
- session id 的短格式，例如 `ses_234...Hh`。
- 终端来源：tmux / Terminal / iTerm / WezTerm / 未知。

会话名称优先级：

1. 用户自定义别名。
2. OpenCode session title。
3. `.sisyphus/boulder.json` 的 `plan_name`。
4. 当前 task title。
5. 项目目录名。
6. 短 session id。

### 4.4 会话操作

每个会话的可用操作要根据状态展示，不要一股脑堆按钮。

基础操作：

- `切换到终端`
- `复制恢复命令`
- `查看详情`
- `运行诊断`

异常状态下的操作：

- `查看为什么卡住`
- `尝试温和中断`
- `用原会话接管`
- `忽略本次提醒`

主会话恢复必须展示即将执行的命令，例如：

```bash
opencode -s ses_xxx
```

并清楚提示：只有确认原主会话不再写入后，才可以接管同一个 session。

### 4.5 设置界面

设置界面必须是 MVP 的一部分，不能留到以后。建议分区如下：

#### 常规

- 开机启动：默认关闭。
- 菜单栏显示模式：图标 / 图标+异常数量。
- 默认语言：中文。
- 外观：跟随系统 / 深色 / 浅色。
- 列表密度：舒适 / 紧凑。

#### 项目范围

- 项目白名单。
- 忽略项目。
- 是否自动发现当前用户目录下的 OpenCode 项目。
- 每个项目可设置显示别名。

#### 会话与终端

- 首选终端：Terminal / iTerm / WezTerm / tmux 优先。
- tmux session 命名规则。
- 无法定位终端时的行为：复制命令 / 打开新终端 / 只显示详情。

#### Watchdog

- 空闲阈值。
- 疑似卡住阈值。
- stale 阈值。
- 子会话自动诊断：开 / 关。
- 子会话自动重开：关 / 仅白名单项目 / 全部允许。
- 子会话最大自动重试次数。

#### 主会话恢复

- 主会话异常时：只提醒 / 询问后恢复 / 允许白名单项目半自动恢复。
- 是否允许发送一次 Ctrl+C。
- 是否允许 `opencode -s <session_id>` 接管。
- 接管前是否总是要求确认：默认必须确认。

#### 通知

- 通知等级：安静 / 标准 / 详细。
- 通知类型：stale、recovered、needs human、takeover failed。
- 免打扰时间。

#### 安全与审计

- 审计日志保留天数。
- 导出脱敏诊断包。
- 清理历史记录。

#### 局域网控制台（第二阶段，默认关闭）

- 是否启用 LAN Dashboard。
- 绑定地址，默认 `127.0.0.1`。
- token / passphrase。
- 白名单项目。
- 一键关闭入口。

## 5. UI 风格要求

Watchtower 要有“给人用的产品感”，不能像命令输出的简单包装。

### 5.1 视觉方向

- 默认深色。
- 极客风格，但不是廉价赛博朋克。
- 像“本机控制塔 / 任务雷达 / 会话舰桥”。
- 信息密度高，但层级清楚。
- 使用卡片、状态点、分组标题、轻量分割线，而不是长表格堆叠。

### 5.2 配色建议

- 背景：近黑、graphite、slate。
- 主文字：高对比但不要刺眼。
- 辅助文字：冷灰。
- Active：绿色。
- Suspect：琥珀色。
- Stale / Failed：红色。
- Recovering：蓝色或青色。
- Accent：可配置，默认偏荧光绿或青色，但只用于关键状态和行动按钮。

### 5.3 字体

- 中文界面使用系统字体，保证可读性。
- session id、日志、命令使用 SF Mono 或 JetBrains Mono。
- 不使用 emoji 当图标；使用 SF Symbols 或一致的 SVG 图标。

### 5.4 文案语气

默认中文文案要短、准、自然。

推荐示例：

- `运行中`
- `疑似卡住`
- `已 18 分钟没有新动作`
- `这个子会话可能已经完成，但计划状态还没同步`
- `先诊断，不会改动文件`
- `确认后用原会话接管`
- `复制恢复命令`
- `需要你确认`

避免：

- `执行恢复编排策略`
- `会话拓扑异常`
- `检测到状态机不一致`
- `Agent lifecycle orchestration failure`
- 生硬英文直译。

## 6. 状态模型

Watchtower 必须有清晰状态模型，不能只显示 raw status。

建议状态：

- `DISCOVERED`：发现了会话，但归属还不完整。
- `ACTIVE`：最近有消息、工具调用或进程活动。
- `IDLE`：短时间无活动，但仍在合理范围。
- `SUSPECT`：出现 retry、长时间无新消息，或输出停滞。
- `BLOCKED`：等待用户输入、权限确认、选择项、hook 卡住。
- `STALE`：超过阈值且没有有效活动。
- `ORPHANED`：子会话存在，但主会话不可见或已退出。
- `RECOVERING`：正在诊断或恢复。
- `TAKEN_OVER`：已通过接管方式恢复。
- `COMPLETED`：任务完成并有证据。
- `NEEDS_HUMAN`：不能安全自动处理，需要用户确认。

状态判断来源优先级：

1. OpenCode DB 最近活动。
2. `.sisyphus/boulder.json` 和 plan 状态。
3. `.sisyphus/evidence/` 是否有任务完成证据。
4. tmux / terminal / process 状态。
5. 终端输出文本。

不要只凭终端里出现 retry 文案就判死。

## 7. Watchdog 与恢复策略

### 7.1 子会话恢复

子会话可以更自动化，但必须有规则：

1. 先只读诊断。
2. 判断是否已有新的 active retry。
3. 如果 evidence 已证明完成，建议或执行“同步计划状态”。
4. 如果没有完成证据且 stale，可以重开子会话。
5. 每个任务最多自动重试 1-2 次。
6. 超过次数后进入 `NEEDS_HUMAN`。

### 7.2 主会话恢复

主会话恢复必须更保守。

推荐流程：

```text
检测到主会话疑似卡住
→ 启动只读 recovery diagnostic
→ 输出结构化诊断结果
→ 用户确认温和中断原终端
→ 确认原主会话不再写入
→ 执行 opencode -s <session_id>
→ 记录审计日志
```

主会话恢复不能与原会话并行写入同一个 session。`opencode -s <session_id>` 是接管，不是旁路观察。

### 7.3 结构化诊断输出

诊断结果建议使用固定 JSON，便于 UI 展示：

```json
{
  "schemaVersion": "watchtower.recovery.v1",
  "sessionId": "ses_xxx",
  "role": "parent",
  "classification": "retrying",
  "confidence": 0.92,
  "evidence": [
    {
      "source": "opencode_db",
      "summary": "18 分钟无新的 message/tool 活动",
      "observedAt": "2026-04-27T12:00:00+08:00"
    }
  ],
  "originalProcess": {
    "pid": 31102,
    "state": "running",
    "activeWriteRisk": false
  },
  "recommendedAction": "interrupt_original_then_resume_same_session",
  "requiresUserApproval": true,
  "operatorMessage": "主会话疑似卡在请求重试，建议先温和中断，再用原会话恢复上下文。"
}
```

## 8. macOS 权限需求

由于用户愿意放行必要权限，应用可以在首次启动时做清晰 onboarding。

权限说明要自然，不要吓人。

- Accessibility：用于聚焦终端窗口、切换到会话。
- Automation：用于控制 Terminal / iTerm / WezTerm。
- Notifications：用于异常会话提醒。
- Local Network：仅启用 LAN Dashboard 时申请。
- Full Disk Access：默认不要求；只有用户启用深度扫描时再提示。

每个权限必须有降级行为。例如没有 Accessibility 时，仍可展示会话列表和复制恢复命令，只是不能自动聚焦终端。

## 9. 数据来源

MVP 可以优先支持这些来源：

- OpenCode session metadata / SQLite DB。
- `.sisyphus/boulder.json`。
- `.sisyphus/plans/*.md`。
- `.sisyphus/evidence/`。
- tmux session/window/pane。
- 进程列表。

不要直接写 OpenCode DB。

修改 `.sisyphus` 状态必须经过明确规则、审计记录和用户确认，第一版最好只做 dry-run 和一键确认。

## 10. 审计与诊断

Watchtower 必须保存本地审计日志。

记录事件：

- 发现会话。
- 状态变化。
- 检测到 stale。
- 诊断开始 / 完成。
- 用户点击恢复。
- 发送温和中断。
- 执行 `opencode -s`。
- 子会话重开。
- 配置变更。
- 权限变更。

审计日志不要记录：

- secrets。
- `.env` 内容。
- 完整 prompt。
- 完整 tool args。
- cookies / tokens。

## 11. 局域网 Web 控制台

LAN Dashboard 有价值，但不是第一阶段必需。

如果加入计划，必须满足：

- 默认关闭。
- 默认只绑定 `127.0.0.1`。
- 开启 LAN 时必须 token。
- 明确显示当前访问地址。
- 只能查看会话、查看状态、在白名单项目创建会话。
- 不允许任意 shell。
- 不允许任意路径输入。
- 所有远程动作写审计日志。

第一阶段可以只留下架构接口，不必实现完整 LAN UI。

## 12. 可配置项清单

Prometheus 规划时应确保这些配置存在或被明确排期：

- `language`: 默认 `zh-CN`。
- `appearance`: system / dark / light。
- `accentColor`。
- `compactMode`。
- `projectWhitelist`。
- `projectIgnoreList`。
- `terminalPreference`。
- `tmuxFirst`。
- `idleThresholdMinutes`。
- `suspectThresholdMinutes`。
- `staleThresholdMinutes`。
- `childAutoDiagnose`。
- `childAutoRelaunchPolicy`。
- `childMaxRetries`。
- `parentRecoveryPolicy`。
- `parentTakeoverRequiresConfirmation`。
- `notificationLevel`。
- `auditRetentionDays`。
- `lanDashboardEnabled`。
- `lanBindAddress`。
- `lanTokenEnabled`。

默认配置必须安全保守。

## 13. 验收标准

第一阶段完成时，应满足：

- 在 M2 Mac 上可以安装并启动 `Watchtower.app`。
- 应用常驻菜单栏。
- 默认界面为中文。
- 支持 dark mode。
- 有设置界面。
- 能读取当前 OpenCode / Sisyphus 会话。
- 会话列表能展示会话名称、项目、角色、状态、最后活动时间。
- 如果会话关联 tmux，可以切换或给出明确 attach 命令。
- 如果无法定位终端，界面给出自然中文解释，而不是报错堆栈。
- 能识别至少一种 stale / retry 风险，并在 UI 中说明原因。
- 主会话恢复使用只读诊断 + 用户确认 + `opencode -s <session_id>` 的保守路径。
- 设置修改后能持久保存。
- 所有恢复动作有本地审计记录。
- 不暴露 secrets。
- 不自动执行高风险命令。

## 14. 测试要求

Prometheus 需要把测试列入计划，不要只写“手动看一下”。

建议测试类型：

- Watchdog 规则单元测试：使用 fixture 模拟 OpenCode DB / Boulder 状态。
- 状态模型测试：ACTIVE、IDLE、SUSPECT、STALE、BLOCKED。
- 配置读写测试。
- 脱敏测试：确保导出诊断包不含 env/token/cookie。
- macOS UI smoke test：能打开主面板和设置页。
- tmux fixture 测试：能解析 session/window/pane。
- 恢复策略测试：确认不会在原主会话仍活跃时启动同 session takeover。

## 15. 推荐项目结构

Prometheus 可以按这个方向规划，但不必机械照抄：

```text
watchtower/
  README.md
  WATCHTOWER_PRODUCT_BRIEF.md
  apps/
    macos/                 # SwiftUI/AppKit app
    helper/                # 可选 Node/TypeScript helper
  packages/
    core/                  # 状态模型、规则、配置 schema
    fixtures/              # 测试 fixture
  docs/
    architecture.md
    security.md
    ux-copy.md
```

如果选择纯 Swift 实现，也可以不建 `apps/helper`，但必须保留清晰的 core/test 分层。

## 16. 给 Prometheus 的规划指令

Prometheus 读取本文件后，应先生成执行计划，而不是直接编码。

计划必须包含：

- MVP 边界。
- 技术栈选择理由。
- macOS 权限方案。
- UI/UX 方案。
- 状态模型。
- OpenCode / Sisyphus 数据读取方案。
- tmux / terminal 切换方案。
- 主会话恢复方案。
- 设置界面字段。
- 本地审计方案。
- 测试与验收步骤。
- 安装交付方式。

计划必须避免：

- 任意 shell 控制。
- 默认 LAN 暴露。
- 自动高风险进程 kill。
- 两个 agent 同时写同一个 session。
- 忽略中文文案质量。

## 17. 产品判断标准

最终交付的 Watchtower 要让用户感觉：

> “我不用一直盯着终端，也知道 AI 会话现在在做什么；如果它卡住了，我能看懂原因，并用一个安全、可控的方式恢复。”

如果界面只是功能列表，或者文案像内部调试面板，就不算完成。
