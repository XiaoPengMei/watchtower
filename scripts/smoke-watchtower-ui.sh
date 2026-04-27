#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EVIDENCE_DIR="${ROOT_DIR}/.sisyphus/evidence"
APP_PATH="${WATCHTOWER_APP_PATH:-${ROOT_DIR}/.sisyphus/derivedData/watchtower/Build/Products/Debug/Watchtower.app}"
CONTENT_VIEW="${ROOT_DIR}/apps/macos/Watchtower/ContentView.swift"
APP_DELEGATE="${ROOT_DIR}/apps/macos/Watchtower/WatchtowerAppDelegate.swift"
APP_FILE="${ROOT_DIR}/apps/macos/Watchtower/WatchtowerApp.swift"
INFO_PLIST="${ROOT_DIR}/apps/macos/Watchtower/Info.plist"
CORE_FILE="${ROOT_DIR}/packages/WatchtowerCore/Sources/WatchtowerCore/WatchtowerCore.swift"
TMP_DIR="${ROOT_DIR}/.sisyphus/tmp"

mkdir -p "${EVIDENCE_DIR}"

usage() {
    cat <<'USAGE'
Usage: scripts/smoke-watchtower-ui.sh <subcommand>

Subcommands:
  launch-popover
  session-card
  degraded-state
  unknown-terminal-fallback
  visible-terminal-behavior
  settings-persist
  parent-recovery-gated
  visible-terminal-audit
  product-smoke
USAGE
}

evidence_path() {
    local task_prefix="${2:-10}"
    printf '%s/task-%s-%s.log' "${EVIDENCE_DIR}" "${task_prefix}" "$1"
}

write_header() {
    local file="$1"
    local scenario="$2"
    {
        printf 'scenario=%s\n' "${scenario}"
        printf 'root=%s\n' "${ROOT_DIR}"
        printf 'app_path=%s\n' "${APP_PATH}"
        printf 'timestamp=%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    } > "${file}"
}

fail_with_evidence() {
    local file="$1"
    local message="$2"
    printf 'result=FAIL\nmessage=%s\n' "${message}" >> "${file}"
    printf '%s\nEvidence: %s\n' "${message}" "${file}" >&2
    exit 1
}

pass_with_evidence() {
    local file="$1"
    local message="$2"
    printf 'result=PASS\nmessage=%s\n' "${message}" >> "${file}"
    printf '%s\nEvidence: %s\n' "${message}" "${file}"
}

require_file_contains() {
    local file="$1"
    local pattern="$2"
    local evidence="$3"
    if ! /usr/bin/grep -Fq "$pattern" "$file"; then
        fail_with_evidence "${evidence}" "Missing expected source marker '${pattern}' in ${file}."
    fi
    printf 'checked=%s contains %s\n' "${file}" "${pattern}" >> "${evidence}"
}

require_file_not_contains() {
    local file="$1"
    local pattern="$2"
    local evidence="$3"
    if /usr/bin/grep -Fq "$pattern" "$file"; then
        fail_with_evidence "${evidence}" "Unexpected source marker '${pattern}' found in ${file}."
    fi
    printf 'checked=%s excludes disallowed marker\n' "${file}" >> "${evidence}"
}

require_built_app() {
    local evidence="$1"
    if [[ ! -d "${APP_PATH}" ]]; then
        fail_with_evidence "${evidence}" "Built Watchtower.app is unavailable at ${APP_PATH}. Run the required xcodebuild first; this environment may be blocked by missing full Xcode."
    fi
}

require_automation_permission() {
    local evidence="$1"
    if ! /usr/bin/osascript -e 'tell application "System Events" to count processes' >> "${evidence}" 2>&1; then
        fail_with_evidence "${evidence}" "macOS automation/accessibility permission is unavailable for System Events; grant permission and retry."
    fi
}

launch_popover() {
    local evidence="$(evidence_path menu-shell)"
    local screenshot="${EVIDENCE_DIR}/task-10-menu-shell.png"
    write_header "${evidence}" "launch-popover"
    require_built_app "${evidence}"
    require_automation_permission "${evidence}"

    /usr/bin/open -g "${APP_PATH}" >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Failed to open Watchtower.app."
    /bin/sleep 1
    /usr/bin/osascript <<'APPLESCRIPT' >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Watchtower process did not become visible to System Events."
tell application "System Events"
    if not (exists process "Watchtower") then error "Watchtower process missing"
end tell
APPLESCRIPT
    /usr/sbin/screencapture -x "${screenshot}" >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Could not capture screenshot evidence."
    printf 'screenshot=%s\nexpected_title=Watchtower\n' "${screenshot}" >> "${evidence}"
    pass_with_evidence "${evidence}" "Watchtower launched and screenshot evidence was recorded."
}

session_card() {
    local evidence="$(evidence_path session-card 11)"
    write_header "${evidence}" "session-card"
    require_file_contains "${CONTENT_VIEW}" "SessionCardView" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SessionDetailView" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerSessionPresentation" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SessionStateEngineResult" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "ses_fixture_parent_123" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "实现 Watchtower MVP" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "projectPath: \"/Users/fixture/watchtower\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "return \"主会话\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "return \"tmux\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"项目\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"角色\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"状态\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"活动\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"计划\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"任务\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"会话\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "MetadataRow(label: \"来源\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "shortIdPrefix = 11" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "shortIdSuffix = 3" "${evidence}"
    require_file_contains "${ROOT_DIR}/packages/WatchtowerCore/Sources/WatchtowerCore/WatchtowerCore.swift" "return \"运行中\"" "${evidence}"
    printf 'expected_short_id=ses_fixture...123\nexpected_project=watchtower\nexpected_terminal_source=tmux\n' >> "${evidence}"
    pass_with_evidence "${evidence}" "Task 11 session card source exposes all required fixture fields and deterministic short id formatting."
}

degraded_state() {
    local evidence="$(evidence_path degraded-state 11)"
    local core_file="${ROOT_DIR}/packages/WatchtowerCore/Sources/WatchtowerCore/WatchtowerCore.swift"
    write_header "${evidence}" "degraded-state"
    require_file_contains "${CONTENT_VIEW}" "DegradedSourceBannerView" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "来源信息不完整" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "有些来源暂时不可读" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "EmptySessionStateView" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "还没有发现会话" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "static let emptyPreview" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "case .idle, .suspect, .degraded" "${evidence}"
    require_file_contains "${core_file}" "信息不完整" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerPalette.statusYellow" "${evidence}"
    pass_with_evidence "${evidence}" "Task 11 degraded and empty states use safe natural Chinese copy and attention styling."
}

unknown_terminal_fallback() {
    local evidence="$(evidence_path unknown-terminal-fallback 11)"
    write_header "${evidence}" "unknown-terminal-fallback"
    require_file_contains "${CONTENT_VIEW}" "终端未知" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "terminalSource: .unknown" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "复制可执行命令" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "已复制命令，请手动打开终端后粘贴运行" "${evidence}"
    require_file_contains "${ROOT_DIR}/packages/WatchtowerCore/Sources/WatchtowerCore/WatchtowerCore.swift" "case copiedCommandFallback" "${evidence}"
    pass_with_evidence "${evidence}" "Task 11 unknown terminal fallback shows copyable executable command guidance in Chinese."
}

visible_terminal_behavior() {
    local evidence="$(evidence_path visible-terminal-behavior 11)"
    write_header "${evidence}" "visible-terminal-behavior"
    require_file_contains "${CONTENT_VIEW}" "tmuxVisibleAction" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "kind: .tmuxAttachOrNewWindow" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "tmux attach-session -t watchtower-main" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "projectOpenPlanAction" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "label: \"复制 tmux 命令\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "label: \"打开终端应用\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "semantic: .copyTerminalCommand" "${evidence}"
    require_file_contains "${ROOT_DIR}/packages/WatchtowerCore/Sources/WatchtowerCore/WatchtowerCore.swift" "VisibleTerminalOpenPlan" "${evidence}"
    require_file_contains "${ROOT_DIR}/packages/WatchtowerCore/Sources/WatchtowerCore/WatchtowerCore.swift" "canRequestTerminalFocus" "${evidence}"
    pass_with_evidence "${evidence}" "Task 11 visible terminal behavior copies tmux/project fallback commands and only labels allowlisted app-open as operational."
}

settings_persist() {
    local evidence="$(evidence_path settings-persist 12)"
    local smoke_root="${TMP_DIR}/watchtower-app-support"
    local harness_dir="${TMP_DIR}/task-12-settings-persist"
    local harness_main="${harness_dir}/main.swift"
    local harness_bin="${harness_dir}/settings-persist"
    write_header "${evidence}" "settings-persist"
    require_file_contains "${APP_FILE}" "WatchtowerSettingsView" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "openSettingsWindow" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "打开 Watchtower 设置" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerSettingsStore(storageRoot: WatchtowerAppStorage.injectedStorageRoot())" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WATCHTOWER_APP_SUPPORT_ROOT" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "OpenCodeLocalDiscovery" "${evidence}"
    require_file_contains "${CORE_FILE}" "default_opencode_sqlite_database" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"常规\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"项目范围\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"会话与终端\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"Watchdog\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"主会话恢复\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"通知\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"安全与审计\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SettingsSectionCard(title: \"局域网控制台（第二阶段，默认关闭）\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Local Network" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Full Disk Access" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "if settings.lanDashboardEnabled" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "if deepScanEnabled" "${evidence}"
    require_file_contains "${CORE_FILE}" "WatchdogRefreshLoop" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "停滞阈值" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "TextField(\"用逗号分隔项目路径\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "TextField(\"路径=别名，用逗号分隔\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Toggle(\"自动发现当前用户 OpenCode 项目\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Picker(\"菜单栏显示模式\"" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "settings.menuBarDisplayMode == .iconWithIssueCount" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Picker(\"tmux session 命名规则\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "tmuxNamingRule: settings.tmuxNamingRule" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Picker(\"无法定位终端时\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "unknownTerminalBehavior: settings.unknownTerminalBehavior" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "ForEach(WatchtowerNotificationType.allCases" "${evidence}"
    require_file_contains "${CORE_FILE}" "shouldNotify(type:" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Toggle(\"启用免打扰时间\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Toggle(\"允许导出脱敏诊断包\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "settings.diagnosticExportEnabled ?" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Toggle(\"按保留天数清理历史记录\"" "${evidence}"
    require_file_contains "${CORE_FILE}" "if settings.historyCleanupEnabled" "${evidence}"
    require_file_contains "${CORE_FILE}" "· 停滞" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "Stale 阈值" "${evidence}"
    require_file_not_contains "${CORE_FILE}" "· Stale" "${evidence}"
    require_file_contains "${INFO_PLIST}" "LSUIElement" "${evidence}"

    /bin/rm -rf "${smoke_root}" "${harness_dir}"
    /bin/mkdir -p "${harness_dir}"
    /bin/cat > "${harness_main}" <<'SWIFT'
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
var settings = WatchtowerSettings.default
settings.appearance = .dark
settings.compactMode = true
settings.menuBarDisplayMode = .iconWithIssueCount
settings.projectScope = ProjectScope(
    whitelist: ["/Users/fixture/watchtower"],
    ignoreList: ["/Users/fixture/watchtower/.build"],
    aliases: ["/Users/fixture/watchtower": "控制塔"]
)
settings.automaticProjectDiscovery = false
settings.tmuxNamingRule = .projectAndSession
settings.unknownTerminalBehavior = .openNewTerminal
settings.notificationTypes = [.stale, .needsHuman]
settings.doNotDisturb = DoNotDisturbSchedule(enabled: true, startTime: "23:00", endTime: "07:30")
settings.diagnosticExportEnabled = false
settings.historyCleanupEnabled = false
settings.thresholds = Thresholds(idleThresholdMinutes: 7, suspectThresholdMinutes: 17, staleThresholdMinutes: 31)
settings.lanDashboardEnabled = false

let store = WatchtowerSettingsStore(storageRoot: root)
try store.save(settings)
let reloaded = store.load().settings
guard reloaded == settings else {
    fputs("settings did not round-trip\n", stderr)
    exit(2)
}
guard reloaded.lanDashboardEnabled == false else {
    fputs("LAN must remain disabled\n", stderr)
    exit(3)
}
print("appearance=\(reloaded.appearance.rawValue)")
print("compactMode=\(reloaded.compactMode)")
print("menuBarDisplayMode=\(reloaded.menuBarDisplayMode.rawValue)")
print("automaticProjectDiscovery=\(reloaded.automaticProjectDiscovery)")
print("tmuxNamingRule=\(reloaded.tmuxNamingRule.rawValue)")
print("unknownTerminalBehavior=\(reloaded.unknownTerminalBehavior.rawValue)")
print("notificationTypes=\(reloaded.notificationTypes.map(\.rawValue).sorted().joined(separator: ","))")
print("doNotDisturb=\(reloaded.doNotDisturb.enabled),\(reloaded.doNotDisturb.startTime),\(reloaded.doNotDisturb.endTime)")
print("diagnosticExportEnabled=\(reloaded.diagnosticExportEnabled)")
print("historyCleanupEnabled=\(reloaded.historyCleanupEnabled)")
print("thresholds=\(reloaded.thresholds.idleThresholdMinutes),\(reloaded.thresholds.suspectThresholdMinutes),\(reloaded.thresholds.staleThresholdMinutes)")
print("lanDashboardEnabled=\(reloaded.lanDashboardEnabled)")
SWIFT
    /usr/bin/swiftc "${CORE_FILE}" "${harness_main}" -o "${harness_bin}" >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Failed to compile settings persistence smoke harness."
    "${harness_bin}" "${smoke_root}" >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Settings persistence smoke harness failed."
    require_file_contains "${smoke_root}/settings.json" '"lanDashboardEnabled" : false' "${evidence}"
    require_file_contains "${smoke_root}/settings.json" '"automaticProjectDiscovery" : false' "${evidence}"
    require_file_contains "${smoke_root}/settings.json" '"menuBarDisplayMode" : "iconWithIssueCount"' "${evidence}"
    require_file_contains "${smoke_root}/settings.json" '"tmuxNamingRule" : "projectAndSession"' "${evidence}"
    require_file_contains "${smoke_root}/settings.json" '"unknownTerminalBehavior" : "openNewTerminal"' "${evidence}"
    require_file_contains "${smoke_root}/settings.json" '"diagnosticExportEnabled" : false' "${evidence}"
    require_file_contains "${smoke_root}/settings.json" '"historyCleanupEnabled" : false' "${evidence}"
    /bin/rm -rf "${harness_dir}"
    pass_with_evidence "${evidence}" "Settings persistence round-tripped through injected .sisyphus/tmp/watchtower-app-support and LAN stayed disabled."
}

parent_recovery_gated() {
    local evidence="$(evidence_path parent-recovery-gated 12)"
    write_header "${evidence}" "parent-recovery-gated"
    require_file_contains "${CONTENT_VIEW}" "role: .parent" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "需要你确认" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "confirmedParentTakeoverSessionId" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "confirmedParentTakeoverSessionId == viewModel.id" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" ".onChange(of: viewModel.id)" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "confirmedParentTakeoverSessionId = nil" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "复制接管命令" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Button(action: { perform(action) })" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Button(action: { perform(takeoverAction) })" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "if action.semantic == .confirmParentTakeover" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "诊断结果：watchtower.recovery.v1" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "diagnosticCompleted" "${evidence}"
    require_file_contains "${CORE_FILE}" "parentTakeoverRequiresConfirmation" "${evidence}"
    require_file_contains "${CORE_FILE}" "requiresUserApproval" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "Process(" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "用原会话接管" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "Button(action: {})" "${evidence}"
    pass_with_evidence "${evidence}" "Parent recovery requires explicit confirmation before the takeover command copy button appears; diagnostics are audited and non-executing."
}

visible_terminal_audit() {
    local evidence="$(evidence_path visible-terminal-audit 12)"
    local audit_root="${TMP_DIR}/task-12-visible-terminal-audit-root"
    local harness_dir="${TMP_DIR}/task-12-visible-terminal-audit"
    local harness_main="${harness_dir}/main.swift"
    local harness_bin="${harness_dir}/visible-terminal-audit"
    local audit_file="${audit_root}/audit/watchtower-audit.jsonl"
    write_header "${evidence}" "visible-terminal-audit"
    require_file_contains "${CONTENT_VIEW}" "terminalLabel" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "tmux" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "terminalFocusAttempted" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "recoveryCommandCopied" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "safeMetadata" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "openAllowlistedTerminalApplication" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "NSWorkspace.shared.openApplication" "${evidence}"
    require_file_contains "${CORE_FILE}" "VisibleTerminalOpenPlan" "${evidence}"
    require_file_contains "${CORE_FILE}" "case terminalFocusAttempted" "${evidence}"
    require_file_contains "${CORE_FILE}" "case recoveryCommandCopied" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "OPENAI_API_KEY" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "sk-live" "${evidence}"
    /bin/rm -rf "${audit_root}" "${harness_dir}"
    /bin/mkdir -p "${harness_dir}"
    /bin/cat > "${harness_main}" <<'SWIFT'
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let auditLog = WatchtowerAuditLog(storageRoot: root)
let settings = WatchtowerSettings.default
try auditLog.append(
    type: .terminalFocusAttempted,
    summary: "已请求切换到终端",
    metadata: ["sessionId": "ses_fixture_parent_123", "actionLabel": "切换到终端", "commandKind": "tmux_attach"],
    settings: settings,
    timestamp: Date(timeIntervalSince1970: 1_800_000_000)
)
try auditLog.append(
    type: .recoveryCommandCopied,
    summary: "已复制恢复命令",
    metadata: ["sessionId": "ses_fixture_child_456", "actionLabel": "复制可执行命令", "commandKind": "copy_recovery_command"],
    settings: settings,
    timestamp: Date(timeIntervalSince1970: 1_800_000_060)
)
print(auditLog.auditFileURL.path)
SWIFT
    /usr/bin/swiftc "${CORE_FILE}" "${harness_main}" -o "${harness_bin}" >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Failed to compile visible terminal audit harness."
    "${harness_bin}" "${audit_root}" >> "${evidence}" 2>&1 || fail_with_evidence "${evidence}" "Visible terminal audit harness failed."
    require_file_contains "${audit_file}" '"type":"terminal_focus_attempted"' "${evidence}"
    require_file_contains "${audit_file}" '"type":"recovery_command_copied"' "${evidence}"
    require_file_contains "${audit_file}" '"commandKind":"tmux_attach"' "${evidence}"
    require_file_contains "${audit_file}" '"commandKind":"copy_recovery_command"' "${evidence}"
    require_file_not_contains "${audit_file}" "/bin/sh" "${evidence}"
    require_file_not_contains "${audit_file}" "toolArgs" "${evidence}"
    /bin/rm -rf "${harness_dir}"
    pass_with_evidence "${evidence}" "Visible terminal action audits terminal focus attempts or copied recovery commands without raw secrets or shell execution."
}

product_smoke() {
    local evidence="$(evidence_path product-smoke 13)"
    local bad_prompt_phrase="prompts / tool args / ""secrets"
    local bad_listener_phrase="server/""listener"
    local bad_terminal_feedback="terminal focus ""attempted"
    local bad_recovery_feedback="recovery command ""copied"
    local bad_terminal_summary="Terminal focus action ""requested"
    local bad_recovery_summary="Recovery command ""copied"
    local bad_takeover_summary="Parent takeover command copied after ""confirmation"
    write_header "${evidence}" "product-smoke"
    require_file_contains "${APP_DELEGATE}" "NSStatusBar.system.statusItem" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "NSPopover" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "tower.control" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "ContentView(onOpenSettings" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "openSettingsWindow" "${evidence}"
    require_file_not_contains "${APP_DELEGATE}" "viewModel: .preview" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "static func runtime" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WATCHTOWER_USE_FIXTURES" "${evidence}"
    require_file_contains "${CORE_FILE}" "OpenCodeLocalDiscovery" "${evidence}"
    require_file_contains "${CORE_FILE}" ".local/share/opencode/opencode.db" "${evidence}"
    require_file_contains "${CORE_FILE}" "SQLITE_OPEN_READONLY" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "OpenCodeSessionAdapter" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "SisyphusAdapter" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "TerminalSourceAdapter" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "打开 Watchtower 设置" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "preferredColorScheme(.dark)" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerPalette.panelBackground" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerPalette.statusGreen" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerPalette.statusYellow" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerPalette.statusRed" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerPalette.statusBlue" "${evidence}"
    require_file_contains "${APP_DELEGATE}" "settings.menuBarDisplayMode == .iconWithIssueCount" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerSpacing.panelPadding" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerMetrics.panelWidth" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Font.system(.caption, design: .monospaced" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "已复制命令，请手动打开终端后粘贴运行" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "来源信息不完整" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "Toggle(\"启用 LAN Dashboard\"" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" ".disabled(true)" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "if settings.lanDashboardEnabled" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "需要你确认" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "confirmedParentTakeoverSessionId == viewModel.id" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "WatchtowerAuditLog" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "openAllowlistedTerminalApplication" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "NSWorkspace.shared.openApplication" "${evidence}"
    require_file_contains "${CONTENT_VIEW}" "复制 tmux 命令" "${evidence}"
    require_file_contains "${CORE_FILE}" "AuditRedactor.redact" "${evidence}"
    require_file_contains "${CORE_FILE}" "[REDACTED]" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "stale / recovered / needs human / takeover failed" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_prompt_phrase}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_listener_phrase}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "不启动 server" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "已记录终端切换请求；没有执行 tmux/open 命令" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "label: \"切换到终端\"" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_terminal_feedback}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_recovery_feedback}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_terminal_summary}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_recovery_summary}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "${bad_takeover_summary}" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "Agent lifecycle orchestration failure" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "执行恢复编排策略" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "检测到状态机不一致" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "万能远程控制器" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "Process(" "${evidence}"
    require_file_not_contains "${CONTENT_VIEW}" "NWListener" "${evidence}"
    require_file_not_contains "${CORE_FILE}" "NWListener" "${evidence}"
    pass_with_evidence "${evidence}" "Task 13 product smoke source checks passed for live-vs-fixture gating, truthful visible terminal actions, reachable settings, Chinese copy, guardrails, and no unsafe shell automation."
}

main() {
    local command="${1:-}"
    case "${command}" in
        launch-popover) launch_popover ;;
        session-card) session_card ;;
        degraded-state) degraded_state ;;
        unknown-terminal-fallback) unknown_terminal_fallback ;;
        visible-terminal-behavior) visible_terminal_behavior ;;
        settings-persist) settings_persist ;;
        parent-recovery-gated) parent_recovery_gated ;;
        visible-terminal-audit) visible_terminal_audit ;;
        product-smoke) product_smoke ;;
        -h|--help|help) usage ;;
        *)
            usage >&2
            exit 64
            ;;
    esac
}

main "$@"
