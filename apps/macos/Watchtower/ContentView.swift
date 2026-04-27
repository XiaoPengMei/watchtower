import AppKit
import SwiftUI
import WatchtowerCore

struct ContentView: View {
    let viewModel: WatchtowerDashboardViewModel
    let onOpenSettings: () -> Void

    init(
        viewModel: WatchtowerDashboardViewModel = .runtime(),
        onOpenSettings: @escaping () -> Void = WatchtowerSettingsWindowOpener.open
    ) {
        self.viewModel = viewModel
        self.onOpenSettings = onOpenSettings
    }

    var body: some View {
        WatchtowerDashboardView(viewModel: viewModel, onOpenSettings: onOpenSettings)
            .preferredColorScheme(.dark)
    }
}

struct WatchtowerDashboardView: View {
    let viewModel: WatchtowerDashboardViewModel
    let onOpenSettings: () -> Void
    @State private var selectedSessionId: String?

    private var activeSession: WatchtowerSessionCardViewModel? {
        if let selectedSessionId,
           let selected = viewModel.sessions.first(where: { $0.id == selectedSessionId }) {
            return selected
        }
        return viewModel.sessions.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.large) {
            header
            statusStrip

            if let degradedNotice = viewModel.degradedNotice {
                DegradedSourceBannerView(notice: degradedNotice)
            }

            if viewModel.sessions.isEmpty {
                EmptySessionStateView(message: viewModel.emptyStateMessage)
            } else {
                sessionList
                if let activeSession {
                    SessionDetailView(viewModel: activeSession)
                }
            }
        }
        .padding(WatchtowerSpacing.panelPadding)
        .frame(width: WatchtowerMetrics.panelWidth, alignment: .leading)
        .background(WatchtowerPalette.panelBackground)
        .overlay(alignment: .topTrailing) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(WatchtowerType.heroSymbol)
                .foregroundStyle(WatchtowerPalette.line.opacity(WatchtowerOpacity.watermark))
                .padding(.top, WatchtowerSpacing.medium)
                .padding(.trailing, WatchtowerSpacing.large)
                .accessibilityHidden(true)
        }
        .onAppear {
            selectedSessionId = selectedSessionId ?? viewModel.sessions.first?.id
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: WatchtowerSpacing.medium) {
            ZStack {
                RoundedRectangle(cornerRadius: WatchtowerRadius.medium, style: .continuous)
                    .fill(WatchtowerPalette.tile)
                    .overlay {
                        RoundedRectangle(cornerRadius: WatchtowerRadius.medium, style: .continuous)
                            .stroke(WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
                    }
                Image(systemName: "tower.control")
                    .font(WatchtowerType.headerSymbol)
                    .foregroundStyle(WatchtowerPalette.accent)
            }
            .frame(width: WatchtowerMetrics.headerIcon, height: WatchtowerMetrics.headerIcon)

            VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                Text("Watchtower")
                    .font(WatchtowerType.title)
                    .foregroundStyle(WatchtowerPalette.primaryText)
                Text("会话舰桥 · 只读状态雷达")
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
            }

            Spacer(minLength: WatchtowerSpacing.medium)

            StatusPillView(summary: viewModel.summary)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(WatchtowerType.headerSymbol)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
                    .frame(width: WatchtowerMetrics.settingsButton, height: WatchtowerMetrics.settingsButton)
                    .background(WatchtowerPalette.tile, in: Circle())
                    .overlay {
                        Circle().stroke(WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
                    }
            }
            .buttonStyle(.plain)
            .help("打开 Watchtower 设置")
            .accessibilityLabel("打开 Watchtower 设置")
        }
    }

    private var statusStrip: some View {
        HStack(spacing: WatchtowerSpacing.small) {
            ForEach(viewModel.statusLegend) { item in
                HStack(spacing: WatchtowerSpacing.xSmall) {
                    Circle()
                        .fill(item.color)
                        .frame(width: WatchtowerMetrics.legendDot, height: WatchtowerMetrics.legendDot)
                    Text(item.label)
                        .font(WatchtowerType.caption)
                        .foregroundStyle(WatchtowerPalette.secondaryText)
                }
                .padding(.horizontal, WatchtowerSpacing.small)
                .padding(.vertical, WatchtowerSpacing.xSmall)
                .background(WatchtowerPalette.tile.opacity(WatchtowerOpacity.tileWash), in: Capsule())
            }
        }
        .accessibilityLabel("状态颜色：绿色正常，黄色关注，红色需要处理，蓝色恢复或诊断")
    }

    private var sessionList: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.medium) {
            HStack {
                Text("当前会话")
                    .font(WatchtowerType.section)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
                    .textCase(.none)
                Spacer()
                Text("\(viewModel.sessions.count) 个会话")
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.tertiaryText)
            }

            ForEach(viewModel.sessions) { session in
                SessionCardView(
                    viewModel: session,
                    isSelected: activeSession?.id == session.id,
                    onSelect: { selectedSessionId = session.id }
                )
            }
        }
    }
}

struct SessionCardView: View {
    let viewModel: WatchtowerSessionCardViewModel
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: WatchtowerSpacing.medium) {
                HStack(alignment: .top, spacing: WatchtowerSpacing.medium) {
                    Circle()
                        .fill(viewModel.statusColor)
                        .frame(width: WatchtowerMetrics.cardStatusDot, height: WatchtowerMetrics.cardStatusDot)
                        .shadow(color: viewModel.statusColor.opacity(WatchtowerOpacity.glow), radius: WatchtowerRadius.glow, x: WatchtowerMetrics.zero, y: WatchtowerMetrics.zero)
                        .padding(.top, WatchtowerSpacing.xSmall)

                    VStack(alignment: .leading, spacing: WatchtowerSpacing.small) {
                        HStack(alignment: .firstTextBaseline, spacing: WatchtowerSpacing.small) {
                            Text(viewModel.title)
                                .font(WatchtowerType.cardTitle)
                                .foregroundStyle(WatchtowerPalette.primaryText)
                                .lineLimit(1)
                            Text(viewModel.statusLabel)
                                .font(WatchtowerType.badge)
                                .foregroundStyle(viewModel.statusColor)
                                .padding(.horizontal, WatchtowerSpacing.small)
                                .padding(.vertical, WatchtowerSpacing.xxSmall)
                                .background(viewModel.statusColor.opacity(WatchtowerOpacity.badge), in: Capsule())
                        }

                        Text(viewModel.reason)
                            .font(WatchtowerType.body)
                            .foregroundStyle(WatchtowerPalette.primaryText.opacity(WatchtowerOpacity.primaryBody))
                            .fixedSize(horizontal: false, vertical: true)

                        metadataGrid

                        HStack(spacing: WatchtowerSpacing.small) {
                            ForEach(viewModel.cardActions) { action in
                                ActionTokenView(action: action)
                            }
                        }
                        .padding(.top, WatchtowerSpacing.xSmall)
                    }
                }
            }
            .padding(WatchtowerSpacing.large)
            .background(WatchtowerPalette.cardBackground, in: RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous)
                    .stroke(isSelected ? WatchtowerPalette.accent.opacity(WatchtowerOpacity.selectedStroke) : WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(viewModel.title)，\(viewModel.statusLabel)，\(viewModel.roleLabel)")
    }

    private var metadataGrid: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
            HStack(alignment: .top, spacing: WatchtowerSpacing.medium) {
                VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                    MetadataRow(label: "项目", value: viewModel.projectName)
                    MetadataRow(label: "角色", value: viewModel.roleLabel)
                    MetadataRow(label: "状态", value: viewModel.statusLabel)
                    MetadataRow(label: "活动", value: viewModel.lastActivityLabel)
                }
                VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                    MetadataRow(label: "计划", value: viewModel.currentPlanName)
                    MetadataRow(label: "任务", value: viewModel.currentTaskName)
                    MetadataRow(label: "会话", value: viewModel.shortSessionId, monospaced: true)
                    MetadataRow(label: "来源", value: viewModel.terminalLabel)
                }
            }
        }
        .padding(.top, WatchtowerSpacing.xSmall)
    }
}

struct SessionDetailView: View {
    let viewModel: WatchtowerSessionCardViewModel
    @State private var confirmedParentTakeoverSessionId: String?
    @State private var actionFeedback: String?
    private let actionController = WatchtowerActionController()

    private var isParentTakeoverConfirmedForCurrentSession: Bool {
        confirmedParentTakeoverSessionId == viewModel.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.medium) {
            HStack(alignment: .firstTextBaseline) {
                Text("会话详情")
                    .font(WatchtowerType.section)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
                Spacer()
                Text(viewModel.shortSessionId)
                    .font(WatchtowerType.mono)
                    .foregroundStyle(WatchtowerPalette.tertiaryText)
            }

            evidenceBlock
            actionGroups

            if let actionFeedback {
                Text(actionFeedback)
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.statusBlue)
                    .padding(WatchtowerSpacing.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WatchtowerPalette.statusBlue.opacity(WatchtowerOpacity.banner), in: RoundedRectangle(cornerRadius: WatchtowerRadius.small, style: .continuous))
            }

            if let commandPreview = viewModel.commandPreview {
                CommandPreviewView(command: commandPreview, guidance: viewModel.commandGuidance)
            }
        }
        .padding(WatchtowerSpacing.large)
        .background(WatchtowerPalette.detailBackground, in: RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous)
                .stroke(WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
        }
    }

    private var evidenceBlock: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.small) {
            Text("判断依据")
                .font(WatchtowerType.badge)
                .foregroundStyle(WatchtowerPalette.tertiaryText)
            ForEach(viewModel.evidenceReasons) { evidence in
                HStack(alignment: .top, spacing: WatchtowerSpacing.small) {
                    Circle()
                        .fill(WatchtowerPalette.line)
                        .frame(width: WatchtowerMetrics.evidenceDot, height: WatchtowerMetrics.evidenceDot)
                        .padding(.top, WatchtowerSpacing.xSmall)
                    Text(evidence.summary)
                        .font(WatchtowerType.caption)
                        .foregroundStyle(WatchtowerPalette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var actionGroups: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.small) {
            ForEach(viewModel.actionGroups) { group in
                VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                    Text(group.title)
                        .font(WatchtowerType.badge)
                        .foregroundStyle(WatchtowerPalette.tertiaryText)
                    HStack(spacing: WatchtowerSpacing.small) {
                        ForEach(group.actions) { action in
                            Button(action: { perform(action) }) {
                                Text(action.label)
                                    .lineLimit(1)
                            }
                            .buttonStyle(WatchtowerActionButtonStyle(prominence: action.prominence))
                            .help(action.detail)
                        }
                        if group.title == "异常处理", isParentTakeoverConfirmedForCurrentSession, let takeoverAction = viewModel.confirmedParentTakeoverAction {
                            Button(action: { perform(takeoverAction) }) {
                                Text(takeoverAction.label)
                                    .lineLimit(1)
                            }
                            .buttonStyle(WatchtowerActionButtonStyle(prominence: takeoverAction.prominence))
                            .help(takeoverAction.detail)
                        }
                    }
                }
            }
        }
        .onChange(of: viewModel.id) { _, _ in
            confirmedParentTakeoverSessionId = nil
            actionFeedback = nil
        }
    }

    private func perform(_ action: WatchtowerActionItem) {
        if action.semantic == .confirmParentTakeover {
            confirmedParentTakeoverSessionId = viewModel.id
            actionFeedback = "已进入确认状态：请确认原主会话不再写入；现在才显示接管命令复制入口。"
            return
        }

        actionFeedback = actionController.perform(action, sessionId: viewModel.id)
    }
}

struct MetadataRow: View {
    let label: String
    let value: String
    var monospaced = false

    var body: some View {
        HStack(spacing: WatchtowerSpacing.small) {
            Text(label)
                .font(WatchtowerType.caption)
                .foregroundStyle(WatchtowerPalette.tertiaryText)
                .frame(width: WatchtowerMetrics.metadataLabelWidth, alignment: .leading)
            Text(value)
                .font(monospaced ? WatchtowerType.mono : WatchtowerType.caption)
                .foregroundStyle(WatchtowerPalette.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

struct ActionTokenView: View {
    let action: WatchtowerActionItem

    var body: some View {
        Text(action.label)
            .font(WatchtowerType.badge)
            .foregroundStyle(action.prominence.foregroundColor)
            .padding(.horizontal, WatchtowerSpacing.small)
            .padding(.vertical, WatchtowerSpacing.xSmall)
            .background(action.prominence.backgroundColor, in: Capsule())
    }
}

struct CommandPreviewView: View {
    let command: String
    let guidance: String?

    var body: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.small) {
            Text("即将复制的命令")
                .font(WatchtowerType.badge)
                .foregroundStyle(WatchtowerPalette.tertiaryText)
            Text(command)
                .font(WatchtowerType.command)
                .foregroundStyle(WatchtowerPalette.primaryText)
                .padding(WatchtowerSpacing.small)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WatchtowerPalette.graphite.opacity(WatchtowerOpacity.commandWell), in: RoundedRectangle(cornerRadius: WatchtowerRadius.small, style: .continuous))
            if let guidance {
                Text(guidance)
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct EmptySessionStateView: View {
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.medium) {
            Image(systemName: "moon.zzz")
                .font(WatchtowerType.emptySymbol)
                .foregroundStyle(WatchtowerPalette.tertiaryText)
            Text("还没有发现会话")
                .font(WatchtowerType.cardTitle)
                .foregroundStyle(WatchtowerPalette.primaryText)
            Text(message)
                .font(WatchtowerType.body)
                .foregroundStyle(WatchtowerPalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            ActionTokenView(action: WatchtowerActionItem(label: "查看详情", detail: "打开详情后可以确认项目范围和数据来源。", prominence: .secondary))
        }
        .padding(WatchtowerSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WatchtowerPalette.cardBackground, in: RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous)
                .stroke(WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
        }
    }
}

struct DegradedSourceBannerView: View {
    let notice: String

    var body: some View {
        HStack(alignment: .top, spacing: WatchtowerSpacing.medium) {
            Image(systemName: "exclamationmark.triangle")
                .font(WatchtowerType.bannerSymbol)
                .foregroundStyle(WatchtowerPalette.statusYellow)
            VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                Text("来源信息不完整")
                    .font(WatchtowerType.badge)
                    .foregroundStyle(WatchtowerPalette.statusYellow)
                Text(notice)
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text("已复制命令，请手动打开终端后粘贴运行。")
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.tertiaryText)
            }
        }
        .padding(WatchtowerSpacing.medium)
        .background(WatchtowerPalette.statusYellow.opacity(WatchtowerOpacity.banner), in: RoundedRectangle(cornerRadius: WatchtowerRadius.medium, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: WatchtowerRadius.medium, style: .continuous)
                .stroke(WatchtowerPalette.statusYellow.opacity(WatchtowerOpacity.selectedStroke), lineWidth: WatchtowerMetrics.hairline)
        }
    }
}

struct StatusPillView: View {
    let summary: WatchtowerStatusSummary

    var body: some View {
        HStack(spacing: WatchtowerSpacing.xSmall) {
            Circle()
                .fill(summary.color)
                .frame(width: WatchtowerMetrics.statusPillDot, height: WatchtowerMetrics.statusPillDot)
                .shadow(color: summary.color.opacity(WatchtowerOpacity.glow), radius: WatchtowerRadius.glow, x: WatchtowerMetrics.zero, y: WatchtowerMetrics.zero)
            Text(summary.label)
                .font(WatchtowerType.badge)
                .foregroundStyle(WatchtowerPalette.primaryText)
        }
        .padding(.horizontal, WatchtowerSpacing.small)
        .padding(.vertical, WatchtowerSpacing.xSmall)
        .background(WatchtowerPalette.tile, in: Capsule())
        .overlay {
            Capsule().stroke(WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
        }
    }
}

struct WatchtowerActionButtonStyle: ButtonStyle {
    let prominence: WatchtowerActionProminence

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(WatchtowerType.badge)
            .foregroundStyle(prominence.foregroundColor)
            .padding(.horizontal, WatchtowerSpacing.small)
            .padding(.vertical, WatchtowerSpacing.xSmall)
            .background(
                prominence.backgroundColor.opacity(configuration.isPressed ? WatchtowerOpacity.pressed : WatchtowerOpacity.solid),
                in: Capsule()
            )
    }
}

struct WatchtowerDashboardViewModel {
    let summary: WatchtowerStatusSummary
    let statusLegend: [WatchtowerStatusLegendItem]
    let sessions: [WatchtowerSessionCardViewModel]
    let degradedNotice: String?
    let emptyStateMessage: String

    init(presentations: [WatchtowerSessionPresentation], degradedNotice: String? = nil) {
        sessions = presentations.map(WatchtowerSessionCardViewModel.init(presentation:))
        summary = WatchtowerStatusSummary(results: presentations.map(\.result))
        self.degradedNotice = degradedNotice
        emptyStateMessage = "Watchtower 暂时没有读到可展示的 OpenCode 会话。你可以稍后刷新，或先复制恢复命令手动打开终端。"
        statusLegend = [
            WatchtowerStatusLegendItem(label: "正常", color: WatchtowerPalette.statusGreen),
            WatchtowerStatusLegendItem(label: "关注", color: WatchtowerPalette.statusYellow),
            WatchtowerStatusLegendItem(label: "处理", color: WatchtowerPalette.statusRed),
            WatchtowerStatusLegendItem(label: "恢复", color: WatchtowerPalette.statusBlue)
        ]
    }

    init(results: [SessionStateEngineResult]) {
        self.init(presentations: results.map { WatchtowerSessionPresentation(result: $0) })
    }

    static func runtime(environment: [String: String] = ProcessInfo.processInfo.environment) -> WatchtowerDashboardViewModel {
        if WatchtowerRuntimeEnvironment.flagEnabled(WatchtowerRuntimeEnvironment.useFixturesKey, environment: environment) {
            return .preview
        }
        return WatchtowerRuntimeSessionLoader(environment: environment).load()
    }

    static let preview = WatchtowerDashboardViewModel(
        presentations: WatchtowerDemoSessionProvider.presentations,
        degradedNotice: "有些来源暂时不可读，以下状态可能不完整；Watchtower 只展示安全动作，不会直接控制未知终端。"
    )

    static let emptyPreview = WatchtowerDashboardViewModel(presentations: [])
}

private struct WatchtowerRuntimeSessionLoader {
    private let environment: [String: String]
    private let fileManager: FileManager

    init(environment: [String: String], fileManager: FileManager = .default) {
        self.environment = environment
        self.fileManager = fileManager
    }

    func load() -> WatchtowerDashboardViewModel {
        let settings = WatchtowerSettingsStore(storageRoot: WatchtowerAppStorage.injectedStorageRoot(environment: environment)).load().settings
        let projectRoots = runtimeProjectRoots(settings: settings)
        let opencodeResults = OpenCodeSessionAdapter(fileManager: fileManager).read(opencodeDiscovery(projectRoots: projectRoots, settings: settings))
        let sisyphusResults = projectRoots.map { SisyphusAdapter(fileManager: fileManager).read(projectRootURL: $0) }
        let terminalResult = runtimeTerminalResult(projectRoots: projectRoots)
        let sessionIds = runtimeSessionIds(opencodeResults: opencodeResults, sisyphusResults: sisyphusResults, terminalResult: terminalResult)
        let presentations = sessionIds.map { sessionId in
            presentation(
                sessionId: sessionId,
                settings: settings,
                opencodeResults: opencodeResults,
                sisyphusResult: sisyphusResult(for: sessionId, from: sisyphusResults),
                terminalResult: terminalResult
            )
        }
        let notice = degradedNotice(opencodeResults: opencodeResults, sisyphusResults: sisyphusResults, terminalResult: terminalResult, projectRoots: projectRoots)
        return WatchtowerDashboardViewModel(presentations: presentations, degradedNotice: notice)
    }

    private func runtimeProjectRoots(settings: WatchtowerSettings) -> [URL] {
        var paths: [String] = []
        paths.append(contentsOf: WatchtowerRuntimeEnvironment.pathList(for: WatchtowerRuntimeEnvironment.projectRootKey, environment: environment))
        paths.append(contentsOf: settings.projectScope.whitelist)

        let currentDirectory = fileManager.currentDirectoryPath
        if fileManager.fileExists(atPath: URL(fileURLWithPath: currentDirectory, isDirectory: true).appendingPathComponent(".sisyphus", isDirectory: true).path) {
            paths.append(currentDirectory)
        }

        return orderedUnique(paths)
            .filter { ignoredPath($0, settings: settings) == false }
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            .filter { directoryExists($0) }
    }

    private func opencodeDiscovery(projectRoots: [URL], settings: WatchtowerSettings) -> OpenCodeSessionDiscoveryResult {
        OpenCodeLocalDiscovery(fileManager: fileManager).discover(
            injectedMetadataPaths: WatchtowerRuntimeEnvironment.pathList(for: WatchtowerRuntimeEnvironment.opencodeMetadataKey, environment: environment),
            projectRoots: projectRoots,
            automaticDiscoveryEnabled: settings.automaticProjectDiscovery
        )
    }

    private func runtimeTerminalResult(projectRoots: [URL]) -> TerminalSourceAdapterResult? {
        let tmuxOutput = WatchtowerRuntimeEnvironment.valueOrFile(valueKey: WatchtowerRuntimeEnvironment.tmuxListPanesKey, fileKey: WatchtowerRuntimeEnvironment.tmuxListPanesFileKey, environment: environment)
        let processOutput = WatchtowerRuntimeEnvironment.valueOrFile(valueKey: WatchtowerRuntimeEnvironment.processListKey, fileKey: WatchtowerRuntimeEnvironment.processListFileKey, environment: environment)
        let hintData = WatchtowerRuntimeEnvironment.dataList(for: WatchtowerRuntimeEnvironment.terminalHintJSONKey, environment: environment)
        let specifiedSessionId = WatchtowerRuntimeEnvironment.sessionIds(environment: environment).first

        guard tmuxOutput.isEmpty == false || processOutput.isEmpty == false || hintData.isEmpty == false || specifiedSessionId != nil else {
            return nil
        }

        return try? TerminalSourceAdapter().parse(
            tmuxListPanesOutput: tmuxOutput,
            processListOutput: processOutput,
            terminalHintJSONs: hintData,
            specifiedProjectPath: projectRoots.first?.path,
            specifiedSessionId: specifiedSessionId
        )
    }

    private func runtimeSessionIds(
        opencodeResults: [OpenCodeSessionSourceResult],
        sisyphusResults: [SisyphusAdapterResult],
        terminalResult: TerminalSourceAdapterResult?
    ) -> [SessionId] {
        var ids = Set<SessionId>()
        ids.formUnion(opencodeResults.compactMap { $0.session?.id })
        ids.formUnion(sisyphusResults.flatMap { Array($0.context.roleHints.keys) })
        ids.formUnion(terminalResult?.attachments.map(\.sessionId) ?? [])
        ids.formUnion(WatchtowerRuntimeEnvironment.sessionIds(environment: environment))
        return ids.sorted { $0.rawValue < $1.rawValue }
    }

    private func presentation(
        sessionId: SessionId,
        settings: WatchtowerSettings,
        opencodeResults: [OpenCodeSessionSourceResult],
        sisyphusResult: SisyphusAdapterResult?,
        terminalResult: TerminalSourceAdapterResult?
    ) -> WatchtowerSessionPresentation {
        let input = SessionStateEngineInput(
            sessionId: sessionId,
            userAlias: projectAlias(for: sessionId, settings: settings, opencodeResults: opencodeResults, sisyphusResult: sisyphusResult),
            opencodeResults: opencodeResults,
            sisyphusResult: sisyphusResult,
            terminalResult: terminalResult
        )
        let result = SessionStateEngine(settings: settings).evaluate(input)
        let attachment = terminalResult?.attachment(for: sessionId)
        let visibleTerminalAction = configuredVisibleTerminalAction(
            for: result.session,
            attachment: attachment,
            settings: settings
        )
        let recoveryCommand = try? WatchtowerCommandPolicy.copyableResumeCommand(sessionId: sessionId)
        let diagnosticCommand = settings.diagnosticExportEnabled ? try? WatchtowerCommandPolicy.readOnlyDiagnosticInvocation(sessionId: sessionId) : nil
        let parentTakeoverCommand = parentTakeoverCommand(for: result.session, attachment: attachment)

        return WatchtowerSessionPresentation(
            result: result,
            currentPlanName: sisyphusResult?.context.planName,
            currentTaskName: sisyphusResult?.context.currentTask?.title,
            visibleTerminalAction: visibleTerminalAction,
            recoveryCommand: recoveryCommand,
            diagnosticCommand: diagnosticCommand,
            parentTakeoverCommand: parentTakeoverCommand
        )
    }

    private func sisyphusResult(for sessionId: SessionId, from results: [SisyphusAdapterResult]) -> SisyphusAdapterResult? {
        results.first { $0.context.roleHints.keys.contains(sessionId) }
    }

    private func configuredVisibleTerminalAction(
        for session: WatchtowerSession,
        attachment: TerminalSessionAttachment?,
        settings: WatchtowerSettings
    ) -> VisibleTerminalAction? {
        if let attachment {
            return configuredAttachmentAction(attachment.visibleTerminalAction, session: session, settings: settings)
        }
        return fallbackVisibleTerminalAction(for: session, settings: settings)
    }

    private func configuredAttachmentAction(
        _ action: VisibleTerminalAction,
        session: WatchtowerSession,
        settings: WatchtowerSettings
    ) -> VisibleTerminalAction? {
        if session.terminalSource == .unknown && settings.unknownTerminalBehavior == .showDetailsOnly {
            return nil
        }
        if session.terminalSource == .tmux, let projectPath = session.projectPath, action.kind == .tmuxAttachOrNewWindow {
            return try? WatchtowerCommandPolicy.visibleTerminalAction(
                projectPath: projectPath,
                sessionId: session.id,
                terminalSource: .tmux,
                tmuxNamingRule: settings.tmuxNamingRule,
                unknownTerminalBehavior: settings.unknownTerminalBehavior
            )
        }
        if (session.terminalSource == .unknown || session.terminalSource == .projectOnly), let projectPath = session.projectPath {
            return fallbackVisibleTerminalAction(for: WatchtowerSession(id: session.id, role: session.role, status: session.status, terminalSource: session.terminalSource, projectPath: projectPath, displayName: session.displayName, lastActivityAt: session.lastActivityAt, evidence: session.evidence), settings: settings)
        }
        return action
    }

    private func fallbackVisibleTerminalAction(for session: WatchtowerSession, settings: WatchtowerSettings) -> VisibleTerminalAction? {
        guard let projectPath = session.projectPath else { return nil }
        return try? WatchtowerCommandPolicy.visibleTerminalAction(
            projectPath: projectPath,
            sessionId: session.id,
            terminalSource: session.terminalSource,
            tmuxNamingRule: settings.tmuxNamingRule,
            unknownTerminalBehavior: settings.unknownTerminalBehavior
        )
    }

    private func projectAlias(
        for sessionId: SessionId,
        settings: WatchtowerSettings,
        opencodeResults: [OpenCodeSessionSourceResult],
        sisyphusResult: SisyphusAdapterResult?
    ) -> String? {
        let projectPath = opencodeResults.first { $0.session?.id == sessionId }?.session?.projectPath
            ?? sisyphusResult?.context.projectRootPath
        guard let projectPath else { return nil }
        return settings.projectScope.aliases[projectPath]
    }

    private func parentTakeoverCommand(for session: WatchtowerSession, attachment: TerminalSessionAttachment?) -> WatchtowerCommand? {
        guard session.role == .parent else { return nil }
        let activeWriteRisk = attachment?.process.activeWriteRisk ?? true
        return try? WatchtowerCommandPolicy.parentTakeoverCommand(
            sessionId: session.id,
            gate: ParentTakeoverGate(requiresUserApproval: true, originalProcessActiveWriteRisk: activeWriteRisk)
        )
    }

    private func degradedNotice(
        opencodeResults: [OpenCodeSessionSourceResult],
        sisyphusResults: [SisyphusAdapterResult],
        terminalResult: TerminalSourceAdapterResult?,
        projectRoots: [URL]
    ) -> String? {
        var reasons: [String] = []
        if opencodeResults.contains(where: { $0.status == .degraded }) {
            reasons.append("OpenCode 元数据部分不可读")
        }
        if sisyphusResults.contains(where: { $0.status == .degraded }) {
            reasons.append("Sisyphus 项目上下文部分不可读")
        }
        if opencodeResults.isEmpty && projectRoots.isEmpty && terminalResult == nil {
            reasons.append("默认运行未读到本机 OpenCode 数据库、项目 .opencode/.sisyphus 或注入来源")
        }
        guard reasons.isEmpty == false else { return nil }
        return reasons.joined(separator: "；") + "。Watchtower 保持只读发现，无法安全定位终端时只提供复制命令。"
    }

    private func ignoredPath(_ path: String, settings: WatchtowerSettings) -> Bool {
        settings.projectScope.ignoreList.contains { ignored in
            let trimmed = ignored.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty == false && path.hasPrefix(trimmed)
        }
    }

    private func directoryExists(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    private func orderedUnique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.isEmpty == false, seen.contains(trimmed) == false else { return false }
            seen.insert(trimmed)
            return true
        }
    }
}

private enum WatchtowerRuntimeEnvironment {
    static let useFixturesKey = "WATCHTOWER_USE_FIXTURES"
    static let projectRootKey = "WATCHTOWER_PROJECT_ROOT"
    static let opencodeMetadataKey = "WATCHTOWER_OPENCODE_METADATA_JSONS"
    static let sessionIdsKey = "WATCHTOWER_SESSION_IDS"
    static let tmuxListPanesKey = "WATCHTOWER_TMUX_LIST_PANES"
    static let tmuxListPanesFileKey = "WATCHTOWER_TMUX_LIST_PANES_FILE"
    static let processListKey = "WATCHTOWER_PROCESS_LIST"
    static let processListFileKey = "WATCHTOWER_PROCESS_LIST_FILE"
    static let terminalHintJSONKey = "WATCHTOWER_TERMINAL_HINT_JSONS"

    static func flagEnabled(_ key: String, environment: [String: String]) -> Bool {
        guard let value = environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else { return false }
        return ["1", "true", "yes", "on"].contains(value)
    }

    static func pathList(for key: String, environment: [String: String]) -> [String] {
        guard let raw = environment[key] else { return [] }
        return raw.split { character in character == ":" || character == "," }
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }
    }

    static func sessionIds(environment: [String: String]) -> [SessionId] {
        pathList(for: sessionIdsKey, environment: environment)
            .filter { $0.range(of: #"^ses_[A-Za-z0-9_]+$"#, options: .regularExpression) != nil }
            .map(SessionId.init(rawValue:))
    }

    static func valueOrFile(valueKey: String, fileKey: String, environment: [String: String]) -> String {
        if let value = environment[valueKey], value.isEmpty == false {
            return value
        }
        guard let path = environment[fileKey], path.isEmpty == false else { return "" }
        return (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
    }

    static func dataList(for key: String, environment: [String: String]) -> [Data] {
        pathList(for: key, environment: environment).compactMap { path in
            try? Data(contentsOf: URL(fileURLWithPath: path, isDirectory: false))
        }
    }
}

enum WatchtowerSettingsWindowOpener {
    static func open() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct WatchtowerSettingsView: View {
    @StateObject private var viewModel: WatchtowerSettingsViewModel

    init(viewModel: WatchtowerSettingsViewModel = WatchtowerSettingsViewModel()) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WatchtowerSpacing.large) {
                settingsHeader
                if let notice = viewModel.recoveryNotice {
                    DegradedSourceBannerView(notice: "设置读取降级：\(notice.reason)。已使用安全默认值，不展示原始文件内容。")
                }
                if let saveState = viewModel.saveState {
                    Text(saveState)
                        .font(WatchtowerType.caption)
                        .foregroundStyle(WatchtowerPalette.statusBlue)
                }
                generalSection
                projectScopeSection
                sessionTerminalSection
                watchdogSection
                parentRecoverySection
                notificationSection
                securityAuditSection
                lanSection
            }
            .padding(WatchtowerSpacing.panelPadding)
        }
        .frame(width: WatchtowerMetrics.settingsWidth)
        .frame(minHeight: WatchtowerMetrics.settingsHeight)
        .background(WatchtowerPalette.panelBackground)
        .preferredColorScheme(.dark)
    }

    private var settingsHeader: some View {
        HStack(alignment: .center, spacing: WatchtowerSpacing.medium) {
            Image(systemName: "slider.horizontal.3")
                .font(WatchtowerType.headerSymbol)
                .foregroundStyle(WatchtowerPalette.accent)
                .frame(width: WatchtowerMetrics.headerIcon, height: WatchtowerMetrics.headerIcon)
                .background(WatchtowerPalette.tile, in: RoundedRectangle(cornerRadius: WatchtowerRadius.medium, style: .continuous))
            VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                Text("Watchtower 设置")
                    .font(WatchtowerType.title)
                    .foregroundStyle(WatchtowerPalette.primaryText)
                Text("保守默认 · 设置会写入 WatchtowerSettingsStore")
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
            }
        }
    }

    private var generalSection: some View {
        SettingsSectionCard(title: "常规", subtitle: "默认中文、菜单栏常驻，启动项保持关闭。") {
            SettingsStaticRow(label: "开机启动", value: "关闭（MVP 不自动注册 Login Item）")
            Picker("外观", selection: settingsBinding(\.appearance)) {
                ForEach(WatchtowerAppearance.allCases, id: \.self) { appearance in
                    Text(appearance.zhCN).tag(appearance)
                }
            }
            Toggle("列表密度：紧凑", isOn: settingsBinding(\.compactMode))
            SettingsStaticRow(label: "默认语言", value: viewModel.settings.language)
            Picker("菜单栏显示模式", selection: settingsBinding(\.menuBarDisplayMode)) {
                ForEach(MenuBarDisplayMode.allCases, id: \.self) { mode in
                    Text(mode.zhCN).tag(mode)
                }
            }
        }
    }

    private var projectScopeSection: some View {
        SettingsSectionCard(title: "项目范围", subtitle: "白名单、忽略项目和别名都会保存；发现逻辑保持只读。") {
            TextField("用逗号分隔项目路径", text: projectWhitelistBinding)
            TextField("用逗号分隔忽略路径", text: projectIgnoreBinding)
            TextField("路径=别名，用逗号分隔", text: projectAliasesBinding)
            Toggle("自动发现当前用户 OpenCode 项目", isOn: settingsBinding(\.automaticProjectDiscovery))
            Toggle("启用可选深度扫描（需要 Full Disk Access 提示）", isOn: $viewModel.deepScanEnabled)
            PermissionStatusView(items: viewModel.permissionItems)
        }
    }

    private var sessionTerminalSection: some View {
        SettingsSectionCard(title: "会话与终端", subtitle: "终端动作只生成受控命令数据，不注入按键。") {
            Picker("首选终端", selection: settingsBinding(\.terminalPreference)) {
                ForEach(TerminalPreference.allCases, id: \.self) { preference in
                    Text(preference.zhCN).tag(preference)
                }
            }
            Picker("tmux session 命名规则", selection: settingsBinding(\.tmuxNamingRule)) {
                ForEach(TmuxNamingRule.allCases, id: \.self) { rule in
                    Text(rule.zhCN).tag(rule)
                }
            }
            Picker("无法定位终端时", selection: settingsBinding(\.unknownTerminalBehavior)) {
                ForEach(UnknownTerminalBehavior.allCases, id: \.self) { behavior in
                    Text(behavior.zhCN).tag(behavior)
                }
            }
        }
    }

    private var watchdogSection: some View {
        SettingsSectionCard(title: "Watchdog", subtitle: WatchdogRefreshLoop.thresholdSummary(settings: viewModel.settings)) {
            Stepper("空闲阈值：\(viewModel.settings.thresholds.idleThresholdMinutes) 分钟", value: settingsBinding(\.thresholds.idleThresholdMinutes), in: 1...240)
            Stepper("疑似卡住阈值：\(viewModel.settings.thresholds.suspectThresholdMinutes) 分钟", value: settingsBinding(\.thresholds.suspectThresholdMinutes), in: 2...480)
            Stepper("停滞阈值：\(viewModel.settings.thresholds.staleThresholdMinutes) 分钟", value: settingsBinding(\.thresholds.staleThresholdMinutes), in: 3...720)
            Toggle("子会话自动诊断", isOn: settingsBinding(\.childAutoDiagnose))
            Picker("子会话自动重开", selection: settingsBinding(\.childAutoRelaunchPolicy)) {
                ForEach(ChildAutoRelaunchPolicy.allCases, id: \.self) { policy in
                    Text(policy.zhCN).tag(policy)
                }
            }
            Stepper("最大自动重试：\(viewModel.settings.childMaxRetries) 次", value: settingsBinding(\.childMaxRetries), in: 0...2)
        }
    }

    private var parentRecoverySection: some View {
        SettingsSectionCard(title: "主会话恢复", subtitle: "接管必须先只读诊断，再由你确认。") {
            Picker("主会话异常时", selection: settingsBinding(\.parentRecoveryPolicy)) {
                ForEach(ParentRecoveryPolicy.allCases, id: \.self) { policy in
                    Text(policy.zhCN).tag(policy)
                }
            }
            Toggle("接管前总是要求确认", isOn: settingsBinding(\.parentTakeoverRequiresConfirmation))
            SettingsStaticRow(label: "Ctrl+C", value: "仅确认后记录请求；MVP 不自动发送")
            SettingsStaticRow(label: "opencode -s 接管", value: "确认状态出现后才显示复制入口")
        }
    }

    private var notificationSection: some View {
        SettingsSectionCard(title: "通知", subtitle: "通知权限只用于异常会话提醒。") {
            Picker("通知等级", selection: settingsBinding(\.notificationLevel)) {
                ForEach(NotificationLevel.allCases, id: \.self) { level in
                    Text(level.zhCN).tag(level)
                }
            }
            ForEach(WatchtowerNotificationType.allCases, id: \.self) { type in
                Toggle(type.zhCN, isOn: notificationTypeBinding(type))
            }
            Toggle("启用免打扰时间", isOn: doNotDisturbEnabledBinding)
            TextField("免打扰开始，例如 22:00", text: doNotDisturbStartBinding)
            TextField("免打扰结束，例如 08:00", text: doNotDisturbEndBinding)
        }
    }

    private var securityAuditSection: some View {
        SettingsSectionCard(title: "安全与审计", subtitle: "审计日志写入本地 JSONL 并脱敏。") {
            Stepper("审计保留：\(viewModel.settings.auditRetentionDays) 天", value: settingsBinding(\.auditRetentionDays), in: 0...90)
            Toggle("允许导出脱敏诊断包", isOn: settingsBinding(\.diagnosticExportEnabled))
            Toggle("按保留天数清理历史记录", isOn: settingsBinding(\.historyCleanupEnabled))
            SettingsStaticRow(label: "导出内容", value: "仅保留摘要，不包含提示词、工具参数或密钥")
        }
    }

    private var lanSection: some View {
        SettingsSectionCard(title: "局域网控制台（第二阶段，默认关闭）", subtitle: "不实现服务器，不打开端口。") {
            Toggle("启用 LAN Dashboard", isOn: settingsBinding(\.lanDashboardEnabled))
                .disabled(true)
            SettingsStaticRow(label: "绑定地址", value: viewModel.settings.lanBindAddress)
            SettingsStaticRow(label: "token / passphrase", value: viewModel.settings.lanTokenEnabled ? "必须启用" : "未启用")
            SettingsStaticRow(label: "一键关闭", value: "当前已关闭；无本地服务或监听端口")
        }
    }

    private func settingsBinding<Value>(_ keyPath: WritableKeyPath<WatchtowerSettings, Value>) -> Binding<Value> {
        Binding(
            get: { viewModel.settings[keyPath: keyPath] },
            set: { viewModel.update(keyPath, to: $0) }
        )
    }

    private var projectWhitelistBinding: Binding<String> {
        Binding(
            get: { viewModel.settings.projectScope.whitelist.joined(separator: ", ") },
            set: { value in
                viewModel.updateSettings { settings in
                    settings.projectScope.whitelist = Self.parseList(value)
                }
            }
        )
    }

    private var projectIgnoreBinding: Binding<String> {
        Binding(
            get: { viewModel.settings.projectScope.ignoreList.joined(separator: ", ") },
            set: { value in
                viewModel.updateSettings { settings in
                    settings.projectScope.ignoreList = Self.parseList(value)
                }
            }
        )
    }

    private var projectAliasesBinding: Binding<String> {
        Binding(
            get: {
                viewModel.settings.projectScope.aliases
                    .sorted { $0.key < $1.key }
                    .map { "\($0.key)=\($0.value)" }
                    .joined(separator: ", ")
            },
            set: { value in
                viewModel.updateSettings { settings in
                    settings.projectScope.aliases = Self.parseAliases(value)
                }
            }
        )
    }

    private func notificationTypeBinding(_ type: WatchtowerNotificationType) -> Binding<Bool> {
        Binding(
            get: { viewModel.settings.notificationTypes.contains(type) },
            set: { enabled in
                viewModel.updateSettings { settings in
                    if enabled {
                        if settings.notificationTypes.contains(type) == false {
                            settings.notificationTypes.append(type)
                        }
                    } else {
                        settings.notificationTypes.removeAll { $0 == type }
                    }
                }
            }
        )
    }

    private var doNotDisturbEnabledBinding: Binding<Bool> {
        Binding(
            get: { viewModel.settings.doNotDisturb.enabled },
            set: { value in
                viewModel.updateSettings { settings in
                    settings.doNotDisturb.enabled = value
                }
            }
        )
    }

    private var doNotDisturbStartBinding: Binding<String> {
        Binding(
            get: { viewModel.settings.doNotDisturb.startTime },
            set: { value in
                viewModel.updateSettings { settings in
                    settings.doNotDisturb.startTime = value
                }
            }
        )
    }

    private var doNotDisturbEndBinding: Binding<String> {
        Binding(
            get: { viewModel.settings.doNotDisturb.endTime },
            set: { value in
                viewModel.updateSettings { settings in
                    settings.doNotDisturb.endTime = value
                }
            }
        )
    }

    private static func parseList(_ value: String) -> [String] {
        value.split { $0 == "," || $0 == "\n" }
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }
    }

    private static func parseAliases(_ value: String) -> [String: String] {
        var aliases: [String: String] = [:]
        for item in parseList(value) {
            let parts = item.split(separator: "=", maxSplits: 1).map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            if parts.count == 2, parts[0].isEmpty == false, parts[1].isEmpty == false {
                aliases[parts[0]] = parts[1]
            }
        }
        return aliases
    }
}

struct SettingsSectionCard<Content: View>: View {
    let title: String
    let subtitle: String
    private let content: Content

    init(title: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.medium) {
            VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
                Text(title)
                    .font(WatchtowerType.section)
                    .foregroundStyle(WatchtowerPalette.accent)
                Text(subtitle)
                    .font(WatchtowerType.caption)
                    .foregroundStyle(WatchtowerPalette.secondaryText)
            }
            content
                .font(WatchtowerType.body)
                .foregroundStyle(WatchtowerPalette.primaryText)
        }
        .padding(WatchtowerSpacing.large)
        .background(WatchtowerPalette.cardBackground, in: RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: WatchtowerRadius.large, style: .continuous)
                .stroke(WatchtowerPalette.line, lineWidth: WatchtowerMetrics.hairline)
        }
    }
}

struct SettingsStaticRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: WatchtowerSpacing.medium) {
            Text(label)
                .font(WatchtowerType.caption)
                .foregroundStyle(WatchtowerPalette.tertiaryText)
                .frame(width: WatchtowerMetrics.settingsLabelWidth, alignment: .leading)
            Text(value)
                .font(WatchtowerType.caption)
                .foregroundStyle(WatchtowerPalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PermissionStatusView: View {
    let items: [PermissionOnboardingItem]

    var body: some View {
        VStack(alignment: .leading, spacing: WatchtowerSpacing.xSmall) {
            ForEach(items) { item in
                HStack(alignment: .top, spacing: WatchtowerSpacing.small) {
                    Circle()
                        .fill(item.requiredNow ? WatchtowerPalette.statusYellow : WatchtowerPalette.line)
                        .frame(width: WatchtowerMetrics.evidenceDot, height: WatchtowerMetrics.evidenceDot)
                        .padding(.top, WatchtowerSpacing.xSmall)
                    VStack(alignment: .leading, spacing: WatchtowerSpacing.xxSmall) {
                        Text(item.name)
                            .font(WatchtowerType.badge)
                            .foregroundStyle(WatchtowerPalette.primaryText)
                        Text(item.copy)
                            .font(WatchtowerType.caption)
                            .foregroundStyle(WatchtowerPalette.secondaryText)
                    }
                }
            }
        }
    }
}

final class WatchtowerSettingsViewModel: ObservableObject {
    @Published var settings: WatchtowerSettings
    @Published var deepScanEnabled = false
    @Published var saveState: String?
    let recoveryNotice: SettingsRecoveryNotice?

    private let store: WatchtowerSettingsStore

    init(store: WatchtowerSettingsStore = WatchtowerSettingsStore(storageRoot: WatchtowerAppStorage.injectedStorageRoot())) {
        self.store = store
        let loadResult = store.load()
        settings = loadResult.settings
        recoveryNotice = loadResult.recoveryNotice
    }

    var permissionItems: [PermissionOnboardingItem] {
        var items = [
            PermissionOnboardingItem(name: "Accessibility", copy: "用于聚焦终端窗口、切换到会话；没有权限时仍可展示会话并复制恢复命令。", requiredNow: true),
            PermissionOnboardingItem(name: "Automation", copy: "用于控制 Terminal / iTerm / WezTerm；MVP 不注入按键，失败时降级为复制命令。", requiredNow: true),
            PermissionOnboardingItem(name: "Notifications", copy: "用于停滞、已恢复、需要人工介入、接管失败提醒。", requiredNow: settings.notificationLevel != .quiet)
        ]
        if settings.lanDashboardEnabled {
            items.append(PermissionOnboardingItem(name: "Local Network", copy: "仅启用 LAN Dashboard 时申请；当前不启动本地服务。", requiredNow: true))
        }
        if deepScanEnabled {
            items.append(PermissionOnboardingItem(name: "Full Disk Access", copy: "仅启用可选深度扫描后提示；首次启动默认不要求。", requiredNow: true))
        }
        return items
    }

    func update<Value>(_ keyPath: WritableKeyPath<WatchtowerSettings, Value>, to value: Value) {
        settings[keyPath: keyPath] = value
        persistSettings()
    }

    func updateSettings(_ transform: (inout WatchtowerSettings) -> Void) {
        transform(&settings)
        persistSettings()
    }

    private func persistSettings() {
        do {
            try store.save(settings)
            saveState = "设置已保存：LAN 默认关闭，存储根目录 \(store.storageRoot.path)"
        } catch {
            saveState = "设置保存失败：\(error.localizedDescription)"
        }
    }
}

struct PermissionOnboardingItem: Identifiable {
    let id = UUID()
    let name: String
    let copy: String
    let requiredNow: Bool
}

struct WatchtowerSessionPresentation: Identifiable {
    let result: SessionStateEngineResult
    let currentPlanName: String?
    let currentTaskName: String?
    let visibleTerminalAction: VisibleTerminalAction?
    let recoveryCommand: WatchtowerCommand?
    let diagnosticCommand: WatchtowerCommand?
    let parentTakeoverCommand: WatchtowerCommand?

    var id: String { result.session.id.rawValue }

    init(
        result: SessionStateEngineResult,
        currentPlanName: String? = nil,
        currentTaskName: String? = nil,
        visibleTerminalAction: VisibleTerminalAction? = nil,
        recoveryCommand: WatchtowerCommand? = nil,
        diagnosticCommand: WatchtowerCommand? = nil,
        parentTakeoverCommand: WatchtowerCommand? = nil
    ) {
        self.result = result
        self.currentPlanName = currentPlanName
        self.currentTaskName = currentTaskName
        self.visibleTerminalAction = visibleTerminalAction
        self.recoveryCommand = recoveryCommand
        self.diagnosticCommand = diagnosticCommand
        self.parentTakeoverCommand = parentTakeoverCommand
    }
}

struct WatchtowerSessionCardViewModel: Identifiable {
    let id: String
    let title: String
    let statusLabel: String
    let statusColor: Color
    let reason: String
    let projectName: String
    let roleLabel: String
    let terminalLabel: String
    let shortSessionId: String
    let lastActivityLabel: String
    let currentPlanName: String
    let currentTaskName: String
    let evidenceReasons: [WatchtowerEvidenceReason]
    let cardActions: [WatchtowerActionItem]
    let actionGroups: [WatchtowerActionGroup]
    let commandPreview: String?
    let commandGuidance: String?
    let confirmedParentTakeoverAction: WatchtowerActionItem?

    init(presentation: WatchtowerSessionPresentation) {
        let result = presentation.result
        let session = result.session
        id = session.id.rawValue
        title = session.displayName ?? Self.shortSessionId(session.id)
        statusLabel = result.statusLabelZhCN
        statusColor = WatchtowerStatusStyle.color(for: session.status)
        reason = result.reasonZhCN
        projectName = session.projectPath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "未绑定项目"
        roleLabel = Self.roleLabel(for: session.role)
        terminalLabel = Self.terminalLabel(for: session.terminalSource)
        shortSessionId = Self.shortSessionId(session.id)
        lastActivityLabel = Self.lastActivityLabel(for: session.lastActivityAt)
        currentPlanName = Self.clean(presentation.currentPlanName) ?? "暂无计划"
        currentTaskName = Self.clean(presentation.currentTaskName) ?? "暂无任务"
        evidenceReasons = Self.evidenceReasons(result: result)

        let actionPlan = WatchtowerSessionActionPlanner.actions(
            session: session,
            visibleTerminalAction: presentation.visibleTerminalAction,
            recoveryCommand: presentation.recoveryCommand,
            diagnosticCommand: presentation.diagnosticCommand,
            parentTakeoverCommand: presentation.parentTakeoverCommand
        )
        cardActions = actionPlan.cardActions
        actionGroups = actionPlan.groups
        commandPreview = actionPlan.commandPreview
        commandGuidance = actionPlan.commandGuidance
        confirmedParentTakeoverAction = actionPlan.confirmedParentTakeoverAction
    }

    private static func shortSessionId(_ sessionId: SessionId) -> String {
        let rawValue = sessionId.rawValue
        guard rawValue.count > WatchtowerText.shortIdThreshold else { return rawValue }
        return "\(rawValue.prefix(WatchtowerText.shortIdPrefix))...\(rawValue.suffix(WatchtowerText.shortIdSuffix))"
    }

    private static func roleLabel(for role: SessionRole) -> String {
        switch role {
        case .parent:
            return "主会话"
        case .child:
            return "子会话"
        case .standalone:
            return "恢复诊断会话"
        case .unknown:
            return "未知角色"
        }
    }

    private static func terminalLabel(for source: TerminalSource) -> String {
        switch source {
        case .tmux:
            return "tmux"
        case .terminalApp:
            return "Terminal"
        case .iTerm2:
            return "iTerm2"
        case .wezTerm:
            return "WezTerm"
        case .projectOnly:
            return "项目路径"
        case .unknown:
            return "终端未知"
        }
    }

    private static func lastActivityLabel(for date: Date?) -> String {
        guard let date else { return "暂无活动时间" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private static func evidenceReasons(result: SessionStateEngineResult) -> [WatchtowerEvidenceReason] {
        let primary = WatchtowerEvidenceReason(summary: result.reasonZhCN)
        let evidence = result.session.evidence.map { WatchtowerEvidenceReason(summary: $0.summary) }
        let combined = [primary] + evidence
        return Array(combined.prefix(WatchtowerText.maxEvidenceReasons))
    }

    private static func clean(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), value.isEmpty == false else { return nil }
        return value
    }
}

enum WatchtowerSessionActionPlanner {
    static func actions(
        session: WatchtowerSession,
        visibleTerminalAction: VisibleTerminalAction?,
        recoveryCommand: WatchtowerCommand?,
        diagnosticCommand: WatchtowerCommand?,
        parentTakeoverCommand: WatchtowerCommand?
    ) -> WatchtowerActionPlan {
        var primary: [WatchtowerActionItem] = []
        var safe: [WatchtowerActionItem] = [
            WatchtowerActionItem(label: "查看详情", detail: "查看判断依据和可复制命令。", prominence: .secondary)
        ]
        var recovery: [WatchtowerActionItem] = []
        var commandPreview: String?
        var commandGuidance: String?
        var confirmedParentTakeoverAction: WatchtowerActionItem?

        if let visibleTerminalAction {
            let item = terminalActionItem(from: visibleTerminalAction)
            primary.append(item)
            commandPreview = visibleTerminalAction.openPlan?.resumeCommand.display ?? visibleTerminalAction.commands.first?.display
            commandGuidance = guidance(from: visibleTerminalAction)
        }

        if let recoveryCommand {
            safe.append(WatchtowerActionItem(label: "复制恢复命令", detail: recoveryCommand.display, commandDisplay: recoveryCommand.display, commandKind: recoveryCommand.kind, semantic: .copyRecoveryCommand, prominence: .secondary))
            commandPreview = commandPreview ?? recoveryCommand.display
        }

        if let diagnosticCommand, needsDiagnostic(session.status) {
            safe.append(WatchtowerActionItem(label: "运行诊断", detail: "先诊断，不会改动文件：\(diagnosticCommand.display)", commandDisplay: diagnosticCommand.display, commandKind: diagnosticCommand.kind, semantic: .readOnlyDiagnostic, prominence: .secondary))
        }

        if needsStuckActions(session.status) {
            recovery.append(WatchtowerActionItem(label: "查看为什么卡住", detail: "只展示已有证据和来源，不读取完整提示词。", prominence: .attention))
            recovery.append(WatchtowerActionItem(label: "尝试温和中断", detail: "仅记录温和中断请求，不发送按键。", semantic: .gentleInterrupt, prominence: .attention))
            recovery.append(WatchtowerActionItem(label: "忽略本次提醒", detail: "只忽略本次提醒，不改变会话状态。", prominence: .secondary))
        }

        if session.role == .parent && needsTakeover(session.status), let parentTakeoverCommand {
            recovery.append(WatchtowerActionItem(label: "需要你确认", detail: "确认原主会话不再写入后，才显示 opencode -s 接管命令复制入口。", semantic: .confirmParentTakeover, prominence: .danger))
            confirmedParentTakeoverAction = WatchtowerActionItem(label: "复制接管命令", detail: "已确认后仅复制接管命令；Watchtower 不自动执行。", commandDisplay: parentTakeoverCommand.display, commandKind: parentTakeoverCommand.kind, semantic: .copyParentTakeoverCommand, prominence: .danger)
        }

        let groups = [
            WatchtowerActionGroup(title: "终端", actions: primary),
            WatchtowerActionGroup(title: "安全操作", actions: safe),
            WatchtowerActionGroup(title: "异常处理", actions: recovery)
        ].filter { $0.actions.isEmpty == false }

        return WatchtowerActionPlan(
            cardActions: Array((primary + safe + recovery).prefix(WatchtowerText.maxCardActions)),
            groups: groups,
            commandPreview: commandPreview,
            commandGuidance: commandGuidance,
            confirmedParentTakeoverAction: confirmedParentTakeoverAction
        )
    }

    private static func terminalActionItem(from action: VisibleTerminalAction) -> WatchtowerActionItem {
        switch action.kind {
        case .tmuxAttachOrNewWindow:
            return WatchtowerActionItem(label: "复制 tmux 命令", detail: action.reason, commandDisplay: action.commands.first?.display, guidance: guidance(from: action), commandKind: action.commands.first?.kind, commandArgv: action.commands.first?.argv, semantic: .copyTerminalCommand, prominence: .attention)
        case .bestEffortFocusRequest:
            return WatchtowerActionItem(label: "打开终端应用", detail: action.reason, commandDisplay: action.commands.first?.display, commandKind: action.commands.first?.kind, commandArgv: action.commands.first?.argv, semantic: .visibleTerminal, prominence: .primary)
        case .openProjectResumePlan:
            return WatchtowerActionItem(label: "复制恢复命令", detail: action.reason, commandDisplay: action.openPlan?.resumeCommand.display, guidance: guidance(from: action), commandKind: action.openPlan?.resumeCommand.kind, commandArgv: action.openPlan?.resumeCommand.argv, semantic: .copyRecoveryCommand, prominence: .attention)
        case .copiedCommandFallback:
            return WatchtowerActionItem(label: "复制可执行命令", detail: action.reason, commandDisplay: action.commands.first?.display, guidance: guidance(from: action), commandKind: action.commands.first?.kind, commandArgv: action.commands.first?.argv, semantic: .copyRecoveryCommand, prominence: .attention)
        }
    }

    private static func guidance(from action: VisibleTerminalAction) -> String? {
        if action.kind == .copiedCommandFallback || action.kind == .openProjectResumePlan || action.kind == .tmuxAttachOrNewWindow {
            return "已复制命令，请手动打开终端后粘贴运行。"
        }
        return action.guidance
    }

    private static func needsDiagnostic(_ status: SessionStatus) -> Bool {
        switch status {
        case .active, .discovered, .completed:
            return false
        case .idle, .suspect, .blocked, .stale, .orphaned, .recovering, .takenOver, .needsHuman, .degraded:
            return true
        }
    }

    private static func needsStuckActions(_ status: SessionStatus) -> Bool {
        switch status {
        case .suspect, .blocked, .stale, .orphaned, .needsHuman:
            return true
        case .active, .idle, .recovering, .takenOver, .completed, .discovered, .degraded:
            return false
        }
    }

    private static func needsTakeover(_ status: SessionStatus) -> Bool {
        switch status {
        case .blocked, .stale, .needsHuman:
            return true
        case .active, .idle, .suspect, .orphaned, .recovering, .takenOver, .completed, .discovered, .degraded:
            return false
        }
    }
}

struct WatchtowerActionPlan {
    let cardActions: [WatchtowerActionItem]
    let groups: [WatchtowerActionGroup]
    let commandPreview: String?
    let commandGuidance: String?
    let confirmedParentTakeoverAction: WatchtowerActionItem?
}

struct WatchtowerActionGroup: Identifiable {
    let title: String
    let actions: [WatchtowerActionItem]

    var id: String { title }
}

struct WatchtowerActionItem: Identifiable {
    let id: String
    let label: String
    let detail: String
    let commandDisplay: String?
    let guidance: String?
    let commandKind: WatchtowerCommandKind?
    let commandArgv: [String]?
    let semantic: WatchtowerActionSemantic
    let prominence: WatchtowerActionProminence

    init(label: String, detail: String, commandDisplay: String? = nil, guidance: String? = nil, commandKind: WatchtowerCommandKind? = nil, commandArgv: [String]? = nil, semantic: WatchtowerActionSemantic = .detail, prominence: WatchtowerActionProminence) {
        id = "\(label)-\(detail)"
        self.label = label
        self.detail = detail
        self.commandDisplay = commandDisplay
        self.guidance = guidance
        self.commandKind = commandKind
        self.commandArgv = commandArgv
        self.semantic = semantic
        self.prominence = prominence
    }
}

enum WatchtowerActionSemantic {
    case detail
    case visibleTerminal
    case copyTerminalCommand
    case copyRecoveryCommand
    case readOnlyDiagnostic
    case confirmParentTakeover
    case copyParentTakeoverCommand
    case gentleInterrupt
}

final class WatchtowerActionController {
    private let auditLog: WatchtowerAuditLog
    private let settingsStore: WatchtowerSettingsStore

    init(
        auditLog: WatchtowerAuditLog = WatchtowerAuditLog(storageRoot: WatchtowerAppStorage.injectedStorageRoot()),
        settingsStore: WatchtowerSettingsStore = WatchtowerSettingsStore(storageRoot: WatchtowerAppStorage.injectedStorageRoot())
    ) {
        self.auditLog = auditLog
        self.settingsStore = settingsStore
    }

    func perform(_ action: WatchtowerActionItem, sessionId: String) -> String {
        let settings = settingsStore.load().settings
        do {
            switch action.semantic {
            case .visibleTerminal:
                let result = openAllowlistedTerminalApplication(action)
                try auditLog.append(type: .terminalFocusAttempted, summary: result.auditSummary, metadata: safeMetadata(action: action, sessionId: sessionId), settings: settings)
                return result.message
            case .copyTerminalCommand:
                copy(command: action.commandDisplay)
                try auditLog.append(type: .terminalFocusAttempted, summary: "已复制手动终端命令", metadata: safeMetadata(action: action, sessionId: sessionId), settings: settings)
                return "已复制终端命令；请手动打开终端后粘贴运行。"
            case .copyRecoveryCommand:
                copy(command: action.commandDisplay)
                try auditLog.append(type: .recoveryCommandCopied, summary: "已复制恢复命令", metadata: safeMetadata(action: action, sessionId: sessionId), settings: settings)
                return "已复制恢复命令，并写入本地审计记录。"
            case .readOnlyDiagnostic:
                try auditLog.append(type: .diagnosticStarted, summary: "已请求只读诊断", metadata: safeMetadata(action: action, sessionId: sessionId), settings: settings)
                try auditLog.append(type: .diagnosticCompleted, summary: "已展示 watchtower.recovery.v1 诊断结果", metadata: ["sessionId": sessionId, "schemaVersion": "watchtower.recovery.v1"], settings: settings)
                return "诊断结果：watchtower.recovery.v1 · 只读诊断已记录，不执行恢复命令。"
            case .copyParentTakeoverCommand:
                copy(command: action.commandDisplay)
                try auditLog.append(type: .takeoverRequested, summary: "已确认后复制主会话接管命令", metadata: safeMetadata(action: action, sessionId: sessionId), settings: settings)
                return "已确认并复制接管命令；Watchtower 没有自动执行。"
            case .gentleInterrupt:
                try auditLog.append(type: .gentleInterruptRequested, summary: "已请求温和中断", metadata: ["sessionId": sessionId], settings: settings)
                return "已记录温和中断请求；MVP 不发送 Ctrl+C。"
            case .detail, .confirmParentTakeover:
                return action.detail
            }
        } catch {
            return "动作审计失败：\(error.localizedDescription)"
        }
    }

    private func copy(command: String?) {
        guard let command, command.isEmpty == false else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    private func openAllowlistedTerminalApplication(_ action: WatchtowerActionItem) -> (message: String, auditSummary: String) {
        guard action.commandKind == .openApplication,
              let argv = action.commandArgv,
              argv.count == 3,
              argv[0] == "open",
              argv[1] == "-a" else {
            copy(command: action.commandDisplay)
            return ("无法安全打开该终端来源；已复制命令，请手动打开终端后粘贴运行。", "终端打开降级为复制命令")
        }

        guard let bundleIdentifier = Self.bundleIdentifier(forApplicationName: argv[2]),
              let applicationURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            copy(command: action.commandDisplay)
            return ("没有找到 \(argv[2])；已复制打开命令，请手动处理。", "终端应用缺失，已复制命令")
        }

        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: applicationURL, configuration: configuration) { _, _ in }
        return ("已请求打开 \(argv[2])；没有执行 tmux、shell 或按键注入。", "已请求打开终端应用")
    }

    private static func bundleIdentifier(forApplicationName applicationName: String) -> String? {
        switch applicationName {
        case "Terminal":
            return "com.apple.Terminal"
        case "iTerm", "iTerm2":
            return "com.googlecode.iterm2"
        case "WezTerm":
            return "com.github.wez.wezterm"
        default:
            return nil
        }
    }

    private func safeMetadata(action: WatchtowerActionItem, sessionId: String) -> [String: String] {
        [
            "sessionId": sessionId,
            "actionLabel": action.label,
            "commandKind": action.commandKind?.rawValue ?? "none"
        ]
    }
}

struct WatchtowerEvidenceReason: Identifiable {
    let id = UUID()
    let summary: String
}

enum WatchtowerActionProminence {
    case primary
    case secondary
    case attention
    case danger

    var foregroundColor: Color {
        switch self {
        case .primary:
            return WatchtowerPalette.graphite
        case .secondary:
            return WatchtowerPalette.secondaryText
        case .attention:
            return WatchtowerPalette.statusYellow
        case .danger:
            return WatchtowerPalette.statusRed
        }
    }

    var backgroundColor: Color {
        switch self {
        case .primary:
            return WatchtowerPalette.accent
        case .secondary:
            return WatchtowerPalette.tile
        case .attention:
            return WatchtowerPalette.statusYellow.opacity(WatchtowerOpacity.badge)
        case .danger:
            return WatchtowerPalette.statusRed.opacity(WatchtowerOpacity.badge)
        }
    }
}

struct WatchtowerStatusSummary {
    let label: String
    let color: Color

    init(results: [SessionStateEngineResult]) {
        guard results.isEmpty == false else {
            label = "等待数据"
            color = WatchtowerPalette.statusYellow
            return
        }

        let statuses = Set(results.map { $0.session.status })
        if statuses.contains(.recovering) || statuses.contains(.takenOver) {
            label = "诊断中"
            color = WatchtowerPalette.statusBlue
        } else if statuses.contains(.stale) || statuses.contains(.blocked) || statuses.contains(.needsHuman) || statuses.contains(.orphaned) {
            label = "需要处理"
            color = WatchtowerPalette.statusRed
        } else if statuses.contains(.suspect) || statuses.contains(.idle) || statuses.contains(.degraded) {
            label = "需要关注"
            color = WatchtowerPalette.statusYellow
        } else {
            label = "全部正常"
            color = WatchtowerPalette.statusGreen
        }
    }
}

struct WatchtowerStatusLegendItem: Identifiable {
    let label: String
    let color: Color

    var id: String { label }
}

enum WatchtowerStatusStyle {
    static func color(for status: SessionStatus) -> Color {
        switch status {
        case .active, .completed, .discovered:
            return WatchtowerPalette.statusGreen
        case .idle, .suspect, .degraded:
            return WatchtowerPalette.statusYellow
        case .stale, .blocked, .orphaned, .needsHuman:
            return WatchtowerPalette.statusRed
        case .recovering, .takenOver:
            return WatchtowerPalette.statusBlue
        }
    }
}

enum WatchtowerDemoSessionProvider {
    static let presentations: [WatchtowerSessionPresentation] = [
        WatchtowerSessionPresentation(
            result: activeParentResult,
            currentPlanName: "Watchtower MVP Native macOS App",
            currentTaskName: "11. Implement session list, detail view, empty/degraded states, and actions UI",
            visibleTerminalAction: tmuxVisibleAction,
            recoveryCommand: parentRecoveryCommand,
            diagnosticCommand: parentDiagnosticCommand
        ),
        WatchtowerSessionPresentation(
            result: suspectChildResult,
            currentPlanName: "Watchtower MVP Native macOS App",
            currentTaskName: "UI smoke for unknown terminal fallback",
            visibleTerminalAction: unknownVisibleAction,
            recoveryCommand: childRecoveryCommand,
            diagnosticCommand: childDiagnosticCommand
        ),
        WatchtowerSessionPresentation(
            result: staleParentResult,
            currentPlanName: "Watchtower MVP Native macOS App",
            currentTaskName: "Visible terminal behavior",
            visibleTerminalAction: projectOpenPlanAction,
            recoveryCommand: staleParentRecoveryCommand,
            diagnosticCommand: staleParentDiagnosticCommand,
            parentTakeoverCommand: staleParentTakeoverCommand
        )
    ]

    private static let activeDate = Date(timeIntervalSince1970: 1_775_000_000)
    private static let suspectDate = Date(timeIntervalSince1970: 1_774_998_200)
    private static let staleDate = Date(timeIntervalSince1970: 1_774_996_400)

    private static let parentSessionId = SessionId(rawValue: "ses_fixture_parent_123")
    private static let childSessionId = SessionId(rawValue: "ses_fixture_child_456")
    private static let staleSessionId = SessionId(rawValue: "ses_fixture_stale_789")

    private static let activeParentResult = SessionStateEngineResult(
        session: WatchtowerSession(
            id: parentSessionId,
            role: .parent,
            status: .active,
            terminalSource: .tmux,
            projectPath: "/Users/fixture/watchtower",
            displayName: "实现 Watchtower MVP",
            lastActivityAt: activeDate,
            evidence: [
                EvidenceItem(source: .opencode, summary: "OpenCode 最近 2 分钟内有新动作。", observedAt: activeDate, confidence: WatchtowerConfidence.high),
                EvidenceItem(source: .tmux, summary: "tmux pane watchtower-main:1.0 仍然可见。", observedAt: activeDate, confidence: WatchtowerConfidence.high)
            ]
        ),
        statusLabelZhCN: SessionStateEngine.label(for: .active),
        reasonZhCN: "OpenCode 最近 2 分钟内有新动作。",
        priority: .opencodeRecentActivity
    )

    private static let suspectChildResult = SessionStateEngineResult(
        session: WatchtowerSession(
            id: childSessionId,
            role: .child,
            status: .suspect,
            terminalSource: .unknown,
            projectPath: "/Users/fixture/watchtower",
            displayName: "UI 烟测子会话",
            lastActivityAt: suspectDate,
            evidence: [
                EvidenceItem(source: .terminalOutput, summary: "输出停在 retry 提示，先按疑似卡住处理。", observedAt: suspectDate, confidence: WatchtowerConfidence.medium),
                EvidenceItem(source: .unknown, summary: "终端来源不可控，只展示复制命令。", observedAt: suspectDate, confidence: WatchtowerConfidence.low)
            ]
        ),
        statusLabelZhCN: SessionStateEngine.label(for: .suspect),
        reasonZhCN: "已 18 分钟没有新动作，先诊断不会改动文件。",
        priority: .terminalOutputHint
    )

    private static let staleParentResult = SessionStateEngineResult(
        session: WatchtowerSession(
            id: staleSessionId,
            role: .parent,
            status: .stale,
            terminalSource: .projectOnly,
            projectPath: "/Users/fixture/watchtower",
            displayName: "恢复主会话",
            lastActivityAt: staleDate,
            evidence: [
                EvidenceItem(source: .sisyphus, summary: "计划仍指向这个主会话，但活动时间已超过阈值。", observedAt: staleDate, confidence: WatchtowerConfidence.medium),
                EvidenceItem(source: .process, summary: "没有发现活跃写入风险，可以准备人工确认。", observedAt: staleDate, confidence: WatchtowerConfidence.medium)
            ]
        ),
        statusLabelZhCN: SessionStateEngine.label(for: .stale),
        reasonZhCN: "主会话长时间没有活动，需要你确认。",
        priority: .sisyphusPlanState
    )

    private static let tmuxVisibleAction: VisibleTerminalAction = {
        let command = try! WatchtowerCommand(
            kind: .tmuxAttach,
            argv: ["tmux", "attach-session", "-t", "watchtower-main"],
            display: "tmux attach-session -t watchtower-main (select watchtower-main:1.0)"
        )
        return VisibleTerminalAction(
            kind: .tmuxAttachOrNewWindow,
            label: "复制 tmux 命令",
            reason: "tmux 来源可控，生成 attach/select 数据指向已知窗口和 pane；当前 UI 复制命令并要求用户手动运行。",
            commands: [command]
        )
    }()

    private static let unknownVisibleAction = try! WatchtowerCommandPolicy.visibleTerminalAction(
        projectPath: "/Users/fixture/watchtower",
        sessionId: childSessionId,
        terminalSource: .unknown
    )

    private static let projectOpenPlanAction = try! TerminalSourceAdapter().parse(
        tmuxListPanesOutput: "",
        processListOutput: "",
        specifiedProjectPath: "/Users/fixture/watchtower",
        specifiedSessionId: staleSessionId
    ).attachments.first?.visibleTerminalAction

    private static let parentRecoveryCommand = try! WatchtowerCommandPolicy.copyableResumeCommand(sessionId: parentSessionId)
    private static let childRecoveryCommand = try! WatchtowerCommandPolicy.copyableResumeCommand(sessionId: childSessionId)
    private static let staleParentRecoveryCommand = try! WatchtowerCommandPolicy.copyableResumeCommand(sessionId: staleSessionId)
    private static let staleParentTakeoverCommand = try! WatchtowerCommandPolicy.parentTakeoverCommand(sessionId: staleSessionId, gate: ParentTakeoverGate(requiresUserApproval: true, originalProcessActiveWriteRisk: false))
    private static let parentDiagnosticCommand = try! WatchtowerCommandPolicy.readOnlyDiagnosticInvocation(sessionId: parentSessionId)
    private static let childDiagnosticCommand = try! WatchtowerCommandPolicy.readOnlyDiagnosticInvocation(sessionId: childSessionId)
    private static let staleParentDiagnosticCommand = try! WatchtowerCommandPolicy.readOnlyDiagnosticInvocation(sessionId: staleSessionId)
}

extension WatchtowerAppearance {
    var zhCN: String {
        switch self {
        case .system: return "跟随系统"
        case .dark: return "深色"
        case .light: return "浅色"
        }
    }
}

extension TerminalPreference {
    var zhCN: String {
        switch self {
        case .terminal: return "Terminal"
        case .iTerm2: return "iTerm"
        case .wezTerm: return "WezTerm"
        case .tmuxFirst: return "tmux 优先"
        }
    }
}

extension MenuBarDisplayMode {
    var zhCN: String {
        switch self {
        case .iconOnly: return "仅图标"
        case .iconWithIssueCount: return "图标 + 异常数量"
        }
    }
}

extension TmuxNamingRule {
    var zhCN: String {
        switch self {
        case .reuseDiscoveredPane: return "优先复用已发现 pane"
        case .shortSessionId: return "使用短 session id"
        case .projectAndSession: return "项目名 + 短 session id"
        }
    }
}

extension UnknownTerminalBehavior {
    var zhCN: String {
        switch self {
        case .copyCommand: return "复制命令"
        case .openNewTerminal: return "打开新终端"
        case .showDetailsOnly: return "只显示详情"
        }
    }
}

extension ChildAutoRelaunchPolicy {
    var zhCN: String {
        switch self {
        case .off: return "关闭"
        case .whitelistOnly: return "仅白名单项目"
        case .allAllowed: return "全部允许"
        }
    }
}

extension ParentRecoveryPolicy {
    var zhCN: String {
        switch self {
        case .remindOnly: return "只提醒"
        case .askBeforeRecover: return "询问后恢复"
        case .allowWhitelistedSemiAutomatic: return "白名单项目半自动恢复"
        }
    }
}

extension NotificationLevel {
    var zhCN: String {
        switch self {
        case .quiet: return "安静"
        case .standard: return "标准"
        case .detailed: return "详细"
        }
    }
}

extension WatchtowerNotificationType {
    var zhCN: String {
        switch self {
        case .stale: return "通知：停滞"
        case .recovered: return "通知：已恢复"
        case .needsHuman: return "通知：需要人工介入"
        case .takeoverFailed: return "通知：接管失败"
        }
    }
}

enum WatchtowerAppStorage {
    static let environmentKey = "WATCHTOWER_APP_SUPPORT_ROOT"

    static func injectedStorageRoot() -> URL? {
        injectedStorageRoot(environment: ProcessInfo.processInfo.environment)
    }

    static func injectedStorageRoot(environment: [String: String]) -> URL? {
        guard let path = environment[environmentKey], path.isEmpty == false else {
            return nil
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }
}

enum WatchtowerPalette {
    static let graphite = Color(red: 0.035, green: 0.045, blue: 0.055)
    static let slate = Color(red: 0.075, green: 0.092, blue: 0.110)
    static let tile = Color(red: 0.112, green: 0.132, blue: 0.154)
    static let line = Color(red: 0.205, green: 0.238, blue: 0.270)
    static let primaryText = Color(red: 0.930, green: 0.950, blue: 0.960)
    static let secondaryText = Color(red: 0.640, green: 0.700, blue: 0.750)
    static let tertiaryText = Color(red: 0.420, green: 0.480, blue: 0.540)
    static let accent = Color(red: 0.380, green: 0.980, blue: 0.800)
    static let statusGreen = Color(red: 0.260, green: 0.900, blue: 0.520)
    static let statusYellow = Color(red: 1.000, green: 0.740, blue: 0.260)
    static let statusRed = Color(red: 1.000, green: 0.330, blue: 0.310)
    static let statusBlue = Color(red: 0.320, green: 0.720, blue: 1.000)

    static var panelBackground: some ShapeStyle {
        LinearGradient(colors: [graphite, slate], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var cardBackground: some ShapeStyle {
        LinearGradient(colors: [tile.opacity(WatchtowerOpacity.cardTop), slate.opacity(WatchtowerOpacity.cardBottom)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var detailBackground: some ShapeStyle {
        LinearGradient(colors: [slate.opacity(WatchtowerOpacity.detailTop), graphite.opacity(WatchtowerOpacity.detailBottom)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

enum WatchtowerType {
    static let title = Font.system(.title2, design: .default, weight: .semibold)
    static let section = Font.system(.caption, design: .default, weight: .semibold)
    static let cardTitle = Font.system(.headline, design: .default, weight: .semibold)
    static let body = Font.system(.subheadline, design: .default, weight: .regular)
    static let caption = Font.system(.caption, design: .default, weight: .regular)
    static let badge = Font.system(.caption2, design: .default, weight: .semibold)
    static let mono = Font.system(.caption, design: .monospaced, weight: .medium)
    static let command = Font.system(.caption, design: .monospaced, weight: .regular)
    static let heroSymbol = Font.system(size: 58, weight: .thin)
    static let headerSymbol = Font.system(size: 18, weight: .semibold)
    static let emptySymbol = Font.system(size: 28, weight: .regular)
    static let bannerSymbol = Font.system(size: 16, weight: .semibold)
}

enum WatchtowerSpacing {
    static let xxSmall: CGFloat = 3
    static let xSmall: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let panelPadding: CGFloat = 20
}

enum WatchtowerRadius {
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 18
    static let glow: CGFloat = 8
}

enum WatchtowerMetrics {
    static let zero: CGFloat = 0
    static let hairline: CGFloat = 1
    static let panelWidth: CGFloat = 520
    static let settingsWidth: CGFloat = 640
    static let settingsHeight: CGFloat = 760
    static let settingsButton: CGFloat = 28
    static let headerIcon: CGFloat = 42
    static let legendDot: CGFloat = 7
    static let statusPillDot: CGFloat = 8
    static let cardStatusDot: CGFloat = 12
    static let evidenceDot: CGFloat = 5
    static let metadataLabelWidth: CGFloat = 34
    static let settingsLabelWidth: CGFloat = 112
}

enum WatchtowerOpacity {
    static let watermark = 0.34
    static let tileWash = 0.72
    static let glow = 0.42
    static let primaryBody = 0.88
    static let badge = 0.14
    static let selectedStroke = 0.65
    static let banner = 0.12
    static let pressed = 0.74
    static let solid = 1.0
    static let commandWell = 0.68
    static let cardTop = 0.95
    static let cardBottom = 0.88
    static let detailTop = 0.92
    static let detailBottom = 0.96
}

enum WatchtowerText {
    static let shortIdThreshold = 16
    static let shortIdPrefix = 11
    static let shortIdSuffix = 3
    static let maxEvidenceReasons = 4
    static let maxCardActions = 3
}

enum WatchtowerConfidence {
    static let high = 0.95
    static let medium = 0.7
    static let low = 0.35
}
