import Foundation
import SQLite3

public struct WatchtowerBuildInfo: Equatable, Sendable {
    public let appName: String
    public let bundleIdentifier: String
    public let minimumMacOSVersion: String
    public let supportedArchitecture: String

    public init(
        appName: String = "Watchtower",
        bundleIdentifier: String = "local.watchtower.app",
        minimumMacOSVersion: String = "14.0",
        supportedArchitecture: String = "arm64"
    ) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.minimumMacOSVersion = minimumMacOSVersion
        self.supportedArchitecture = supportedArchitecture
    }

    public static let current = WatchtowerBuildInfo()
}

public struct SessionId: Codable, Equatable, Hashable, Sendable, RawRepresentable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public enum SessionRole: String, Codable, Equatable, Sendable {
    case parent
    case child
    case standalone
    case unknown
}

public enum SessionStatus: String, Codable, Equatable, Sendable {
    case discovered = "DISCOVERED"
    case active = "ACTIVE"
    case idle = "IDLE"
    case suspect = "SUSPECT"
    case blocked = "BLOCKED"
    case stale = "STALE"
    case orphaned = "ORPHANED"
    case recovering = "RECOVERING"
    case takenOver = "TAKEN_OVER"
    case completed = "COMPLETED"
    case needsHuman = "NEEDS_HUMAN"
    case degraded = "DEGRADED"
}

public enum TerminalSource: String, Codable, Equatable, Sendable {
    case tmux
    case terminalApp
    case iTerm2
    case wezTerm
    case projectOnly
    case unknown
}

public enum EvidenceSource: String, Codable, Equatable, Sendable {
    case opencode
    case sisyphus
    case evidence
    case tmux
    case process
    case terminalOutput
    case unknown
}

public struct EvidenceItem: Codable, Equatable, Sendable {
    public let source: EvidenceSource
    public let summary: String
    public let observedAt: Date
    public let confidence: Double

    public init(
        source: EvidenceSource,
        summary: String,
        observedAt: Date,
        confidence: Double
    ) {
        self.source = source
        self.summary = summary
        self.observedAt = observedAt
        self.confidence = confidence
    }
}

public struct ProjectScope: Codable, Equatable, Sendable {
    public var whitelist: [String]
    public var ignoreList: [String]
    public var aliases: [String: String]

    public init(whitelist: [String] = [], ignoreList: [String] = [], aliases: [String: String] = [:]) {
        self.whitelist = whitelist
        self.ignoreList = ignoreList
        self.aliases = aliases
    }

    private enum CodingKeys: String, CodingKey {
        case whitelist
        case ignoreList
        case aliases
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        whitelist = try container.decodeIfPresent([String].self, forKey: .whitelist) ?? []
        ignoreList = try container.decodeIfPresent([String].self, forKey: .ignoreList) ?? []
        aliases = try container.decodeIfPresent([String: String].self, forKey: .aliases) ?? [:]
    }

    public static let empty = ProjectScope()
}

public struct WatchtowerSession: Codable, Equatable, Sendable {
    public var id: SessionId
    public var role: SessionRole
    public var status: SessionStatus
    public var terminalSource: TerminalSource
    public var projectPath: String?
    public var displayName: String?
    public var lastActivityAt: Date?
    public var evidence: [EvidenceItem]

    public init(
        id: SessionId,
        role: SessionRole = .unknown,
        status: SessionStatus = .discovered,
        terminalSource: TerminalSource = .unknown,
        projectPath: String? = nil,
        displayName: String? = nil,
        lastActivityAt: Date? = nil,
        evidence: [EvidenceItem] = []
    ) {
        self.id = id
        self.role = role
        self.status = status
        self.terminalSource = terminalSource
        self.projectPath = projectPath
        self.displayName = displayName
        self.lastActivityAt = lastActivityAt
        self.evidence = evidence
    }
}

public struct OpenCodeTerminalInfo: Codable, Equatable, Sendable {
    public let source: TerminalSource
    public let sessionName: String?
    public let windowIndex: Int?
    public let paneIndex: Int?

    public init(
        source: TerminalSource,
        sessionName: String? = nil,
        windowIndex: Int? = nil,
        paneIndex: Int? = nil
    ) {
        self.source = source
        self.sessionName = sessionName
        self.windowIndex = windowIndex
        self.paneIndex = paneIndex
    }
}

public struct OpenCodeSessionSnapshot: Codable, Equatable, Sendable {
    public let id: SessionId
    public let title: String?
    public let projectPath: String?
    public let projectName: String?
    public let lastActivityAt: Date?
    public let roleHint: SessionRole
    public let statusHint: SessionStatus
    public let terminalInfo: OpenCodeTerminalInfo?
    public let rawSourceConfidence: Double

    public init(
        id: SessionId,
        title: String?,
        projectPath: String?,
        projectName: String?,
        lastActivityAt: Date?,
        roleHint: SessionRole,
        statusHint: SessionStatus,
        terminalInfo: OpenCodeTerminalInfo?,
        rawSourceConfidence: Double
    ) {
        self.id = id
        self.title = title
        self.projectPath = projectPath
        self.projectName = projectName
        self.lastActivityAt = lastActivityAt
        self.roleHint = roleHint
        self.statusHint = statusHint
        self.terminalInfo = terminalInfo
        self.rawSourceConfidence = rawSourceConfidence
    }

    public var watchtowerSession: WatchtowerSession {
        WatchtowerSession(
            id: id,
            role: roleHint,
            status: statusHint,
            terminalSource: terminalInfo?.source ?? .unknown,
            projectPath: projectPath,
            displayName: title ?? projectName,
            lastActivityAt: lastActivityAt,
            evidence: [
                EvidenceItem(
                    source: .opencode,
                    summary: "OpenCode session metadata parsed",
                    observedAt: lastActivityAt ?? Date(timeIntervalSince1970: 0),
                    confidence: rawSourceConfidence
                )
            ]
        )
    }
}

public struct OpenCodeSessionSourceCandidate: Codable, Equatable, Sendable {
    public let metadataURL: URL
    public let sourceDescription: String

    public init(metadataURL: URL, sourceDescription: String = "opencode_session_metadata") {
        self.metadataURL = metadataURL
        self.sourceDescription = sourceDescription
    }
}

public struct OpenCodeSessionDiscoveryResult: Codable, Equatable, Sendable {
    public let candidates: [OpenCodeSessionSourceCandidate]

    public init(candidates: [OpenCodeSessionSourceCandidate]) {
        self.candidates = candidates
    }
}

public struct OpenCodeLocalDiscovery: @unchecked Sendable {
    private let fileManager: FileManager
    private let homeDirectory: URL

    public init(fileManager: FileManager = .default, homeDirectory: URL? = nil) {
        self.fileManager = fileManager
        self.homeDirectory = homeDirectory ?? fileManager.homeDirectoryForCurrentUser
    }

    public func discover(
        injectedMetadataPaths: [String] = [],
        projectRoots: [URL] = [],
        automaticDiscoveryEnabled: Bool = true
    ) -> OpenCodeSessionDiscoveryResult {
        var candidates: [OpenCodeSessionSourceCandidate] = injectedMetadataPaths.map {
            OpenCodeSessionSourceCandidate(
                metadataURL: URL(fileURLWithPath: $0, isDirectory: false),
                sourceDescription: "injected_opencode_metadata"
            )
        }

        candidates.append(contentsOf: projectRoots.flatMap(projectCandidates))

        if automaticDiscoveryEnabled {
            candidates.append(contentsOf: defaultHomeCandidates())
        }

        return OpenCodeSessionDiscoveryResult(candidates: orderedExistingCandidates(candidates))
    }

    private func defaultHomeCandidates() -> [OpenCodeSessionSourceCandidate] {
        let relativePaths = [
            ".local/share/opencode/opencode.db",
            ".local/share/opencode/storage/opencode.db",
            ".opencode/opencode.db",
            "Library/Application Support/opencode/opencode.db",
            "Library/Application Support/OpenCode/opencode.db"
        ]

        return relativePaths.map { relativePath in
            OpenCodeSessionSourceCandidate(
                metadataURL: homeDirectory.appendingPathComponent(relativePath, isDirectory: false),
                sourceDescription: "default_opencode_sqlite_database"
            )
        }
    }

    private func projectCandidates(projectRoot: URL) -> [OpenCodeSessionSourceCandidate] {
        [
            (".opencode/opencode.db", "project_opencode_sqlite_database"),
            (".opencode/session.json", "project_opencode_session_metadata"),
            (".opencode/session-metadata.json", "project_opencode_session_metadata"),
            (".opencode/metadata.json", "project_opencode_session_metadata")
        ].map { relativePath, description in
            OpenCodeSessionSourceCandidate(
                metadataURL: projectRoot.appendingPathComponent(relativePath, isDirectory: false),
                sourceDescription: description
            )
        }
    }

    private func orderedExistingCandidates(_ candidates: [OpenCodeSessionSourceCandidate]) -> [OpenCodeSessionSourceCandidate] {
        var seen = Set<String>()
        return candidates.filter { candidate in
            let path = candidate.metadataURL.path
            guard seen.contains(path) == false else { return false }
            seen.insert(path)
            var isDirectory: ObjCBool = false
            return fileManager.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue == false
        }
    }
}

public enum OpenCodeSessionSourceStatus: String, Codable, Equatable, Sendable {
    case parsed
    case degraded
}

public struct OpenCodeSessionSourceResult: Codable, Equatable, Sendable {
    public let status: OpenCodeSessionSourceStatus
    public let candidate: OpenCodeSessionSourceCandidate
    public let session: OpenCodeSessionSnapshot?
    public let errorSummary: String?
    public let rawSourceConfidence: Double

    public init(
        status: OpenCodeSessionSourceStatus,
        candidate: OpenCodeSessionSourceCandidate,
        session: OpenCodeSessionSnapshot?,
        errorSummary: String?,
        rawSourceConfidence: Double
    ) {
        self.status = status
        self.candidate = candidate
        self.session = session
        self.errorSummary = errorSummary
        self.rawSourceConfidence = rawSourceConfidence
    }
}

public final class OpenCodeSessionAdapter: @unchecked Sendable {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func read(_ discoveryResult: OpenCodeSessionDiscoveryResult) -> [OpenCodeSessionSourceResult] {
        discoveryResult.candidates.flatMap(readAll)
    }

    public func read(_ candidate: OpenCodeSessionSourceCandidate) -> OpenCodeSessionSourceResult {
        if isSQLiteCandidate(candidate) {
            return readSQLiteDatabase(candidate).first ?? degradedResult(
                candidate: candidate,
                reason: "opencode_sqlite_sessions_unavailable",
                error: nil
            )
        }

        return readJSONMetadata(candidate)
    }

    private func readAll(_ candidate: OpenCodeSessionSourceCandidate) -> [OpenCodeSessionSourceResult] {
        if isSQLiteCandidate(candidate) {
            return readSQLiteDatabase(candidate)
        }
        return [readJSONMetadata(candidate)]
    }

    private func readJSONMetadata(_ candidate: OpenCodeSessionSourceCandidate) -> OpenCodeSessionSourceResult {
        do {
            guard fileManager.fileExists(atPath: candidate.metadataURL.path) else {
                return degradedResult(
                    candidate: candidate,
                    reason: "opencode_metadata_missing",
                    error: nil
                )
            }

            let data = try Data(contentsOf: candidate.metadataURL)
            let rawSession = try Self.makeDecoder().decode(RawOpenCodeSession.self, from: data)
            let snapshot = rawSession.snapshot(rawSourceConfidence: 0.95)
            return OpenCodeSessionSourceResult(
                status: .parsed,
                candidate: candidate,
                session: snapshot,
                errorSummary: nil,
                rawSourceConfidence: snapshot.rawSourceConfidence
            )
        } catch {
            return degradedResult(
                candidate: candidate,
                reason: "opencode_metadata_unreadable_or_invalid",
                error: error
            )
        }
    }

    private func readSQLiteDatabase(_ candidate: OpenCodeSessionSourceCandidate) -> [OpenCodeSessionSourceResult] {
        guard fileManager.fileExists(atPath: candidate.metadataURL.path) else {
            return [degradedResult(candidate: candidate, reason: "opencode_sqlite_missing", error: nil)]
        }

        var db: OpaquePointer?
        guard sqlite3_open_v2(candidate.metadataURL.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            defer { if db != nil { sqlite3_close(db) } }
            return [degradedResult(candidate: candidate, reason: "opencode_sqlite_unreadable", error: nil)]
        }
        defer { sqlite3_close(db) }

        let query = """
        SELECT id, directory, title, time_updated, parent_id
        FROM session
        WHERE time_archived IS NULL
        ORDER BY time_updated DESC
        LIMIT 50
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK, let statement else {
            return [degradedResult(candidate: candidate, reason: "opencode_sqlite_query_unavailable", error: nil)]
        }
        defer { sqlite3_finalize(statement) }

        var results: [OpenCodeSessionSourceResult] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let sessionId = sqliteText(statement, index: 0) else { continue }
            let projectPath = sqliteText(statement, index: 1)
            let title = sqliteText(statement, index: 2)
            let updatedAt = sqliteDate(statement, index: 3)
            let parentId = sqliteText(statement, index: 4)
            let snapshot = OpenCodeSessionSnapshot(
                id: SessionId(rawValue: sessionId),
                title: title,
                projectPath: projectPath,
                projectName: projectPath.map { URL(fileURLWithPath: $0).lastPathComponent },
                lastActivityAt: updatedAt,
                roleHint: parentId == nil ? .parent : .child,
                statusHint: .discovered,
                terminalInfo: nil,
                rawSourceConfidence: 0.8
            )
            results.append(OpenCodeSessionSourceResult(
                status: .parsed,
                candidate: candidate,
                session: snapshot,
                errorSummary: nil,
                rawSourceConfidence: snapshot.rawSourceConfidence
            ))
        }

        if results.isEmpty {
            return [degradedResult(candidate: candidate, reason: "opencode_sqlite_sessions_empty", error: nil)]
        }

        return results
    }

    private func isSQLiteCandidate(_ candidate: OpenCodeSessionSourceCandidate) -> Bool {
        candidate.metadataURL.pathExtension.lowercased() == "db"
            || candidate.sourceDescription.localizedCaseInsensitiveContains("sqlite")
    }

    private func sqliteText(_ statement: OpaquePointer, index: Int32) -> String? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL,
              let value = sqlite3_column_text(statement, index) else {
            return nil
        }
        let text = String(cString: value).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func sqliteDate(_ statement: OpaquePointer, index: Int32) -> Date? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        let rawValue = sqlite3_column_int64(statement, index)
        guard rawValue > 0 else { return nil }
        let seconds = rawValue > 10_000_000_000 ? Double(rawValue) / 1_000 : Double(rawValue)
        return Date(timeIntervalSince1970: seconds)
    }

    private func degradedResult(
        candidate: OpenCodeSessionSourceCandidate,
        reason: String,
        error: Error?
    ) -> OpenCodeSessionSourceResult {
        let safeSummary = Self.safeErrorSummary(
            reason: reason,
            metadataURL: candidate.metadataURL,
            error: error
        )
        return OpenCodeSessionSourceResult(
            status: .degraded,
            candidate: candidate,
            session: nil,
            errorSummary: safeSummary,
            rawSourceConfidence: 0
        )
    }

    private static func safeErrorSummary(reason: String, metadataURL: URL, error: Error?) -> String {
        var parts = [
            reason,
            "source=opencode",
            "file=\(metadataURL.lastPathComponent)"
        ]
        if let error {
            parts.append("error=\(String(describing: type(of: error)))")
        }
        return AuditRedactor.redact(parts.joined(separator: "; "))
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

private struct RawOpenCodeSession: Decodable {
    let sessionId: String
    let title: String?
    let role: String?
    let projectPath: String?
    let status: String?
    let lastActivityISO8601: Date?
    let terminal: RawOpenCodeTerminal?

    func snapshot(rawSourceConfidence: Double) -> OpenCodeSessionSnapshot {
        OpenCodeSessionSnapshot(
            id: SessionId(rawValue: sessionId),
            title: title,
            projectPath: projectPath,
            projectName: projectPath.map { URL(fileURLWithPath: $0).lastPathComponent },
            lastActivityAt: lastActivityISO8601,
            roleHint: Self.roleHint(from: role),
            statusHint: Self.statusHint(from: status),
            terminalInfo: terminal?.info,
            rawSourceConfidence: rawSourceConfidence
        )
    }

    private static func roleHint(from value: String?) -> SessionRole {
        guard let value else { return .unknown }
        return SessionRole(rawValue: value.lowercased()) ?? .unknown
    }

    private static func statusHint(from value: String?) -> SessionStatus {
        switch value?.lowercased() {
        case "active", "running":
            return .active
        case "idle":
            return .idle
        case "suspect":
            return .suspect
        case "blocked":
            return .blocked
        case "stale":
            return .stale
        case "orphaned":
            return .orphaned
        case "recovering":
            return .recovering
        case "completed", "done":
            return .completed
        case "needs_human", "needs-human":
            return .needsHuman
        case "degraded":
            return .degraded
        default:
            return .discovered
        }
    }
}

private struct RawOpenCodeTerminal: Decodable {
    let source: String?
    let sessionName: String?
    let windowIndex: Int?
    let paneIndex: Int?

    var info: OpenCodeTerminalInfo {
        OpenCodeTerminalInfo(
            source: terminalSource(from: source),
            sessionName: sessionName,
            windowIndex: windowIndex,
            paneIndex: paneIndex
        )
    }

    private func terminalSource(from value: String?) -> TerminalSource {
        switch value?.lowercased() {
        case "tmux":
            return .tmux
        case "terminal", "terminalapp", "terminal.app":
            return .terminalApp
        case "iterm", "iterm2":
            return .iTerm2
        case "wezterm":
            return .wezTerm
        case "project-only", "projectonly":
            return .projectOnly
        default:
            return .unknown
        }
    }
}

public enum SisyphusSourceStatus: String, Codable, Equatable, Sendable {
    case parsed
    case degraded
}

public struct SisyphusTaskContext: Codable, Equatable, Sendable {
    public let number: Int?
    public let title: String?
    public let statusHint: SessionStatus
    public let evidenceHints: [String]

    public init(
        number: Int?,
        title: String?,
        statusHint: SessionStatus = .discovered,
        evidenceHints: [String] = []
    ) {
        self.number = number
        self.title = title
        self.statusHint = statusHint
        self.evidenceHints = evidenceHints
    }
}

public struct SisyphusPlanContext: Codable, Equatable, Sendable {
    public let projectRootPath: String
    public let planName: String?
    public let currentTask: SisyphusTaskContext?
    public let roleHints: [SessionId: SessionRole]
    public let evidenceHints: [String]
    public let sourceConfidence: Double

    public init(
        projectRootPath: String,
        planName: String?,
        currentTask: SisyphusTaskContext?,
        roleHints: [SessionId: SessionRole] = [:],
        evidenceHints: [String] = [],
        sourceConfidence: Double
    ) {
        self.projectRootPath = projectRootPath
        self.planName = planName
        self.currentTask = currentTask
        self.roleHints = roleHints
        self.evidenceHints = evidenceHints
        self.sourceConfidence = sourceConfidence
    }
}

public struct SisyphusAdapterResult: Codable, Equatable, Sendable {
    public let status: SisyphusSourceStatus
    public let context: SisyphusPlanContext
    public let errorSummary: String?

    public init(status: SisyphusSourceStatus, context: SisyphusPlanContext, errorSummary: String?) {
        self.status = status
        self.context = context
        self.errorSummary = errorSummary
    }
}

public final class SisyphusAdapter: @unchecked Sendable {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func read(projectRootURL: URL) -> SisyphusAdapterResult {
        let sisyphusURL = projectRootURL.appendingPathComponent(".sisyphus", isDirectory: true)
        guard directoryExists(at: sisyphusURL) else {
            return degradedResult(
                projectRootURL: projectRootURL,
                reason: "sisyphus_directory_missing",
                fileName: ".sisyphus",
                error: nil
            )
        }

        let evidenceHints = readEvidenceHints(in: sisyphusURL)
        let boulderResult = readBoulder(at: sisyphusURL.appendingPathComponent("boulder.json", isDirectory: false))
        let planContext = readPlanContext(
            plansURL: sisyphusURL.appendingPathComponent("plans", isDirectory: true),
            preferredPlanName: boulderResult.boulder?.planName,
            fallbackTask: boulderResult.boulder?.currentTask,
            evidenceHints: evidenceHints
        )

        let context = SisyphusPlanContext(
            projectRootPath: projectRootURL.path,
            planName: boulderResult.boulder?.planName ?? planContext.planName,
            currentTask: planContext.currentTask ?? boulderResult.boulder?.currentTask,
            roleHints: boulderResult.boulder?.roleHints ?? [:],
            evidenceHints: evidenceHints,
            sourceConfidence: boulderResult.errorSummary == nil ? 0.85 : 0.35
        )

        if let errorSummary = boulderResult.errorSummary {
            return SisyphusAdapterResult(status: .degraded, context: context, errorSummary: errorSummary)
        }

        if context.planName == nil && context.currentTask == nil && evidenceHints.isEmpty {
            return SisyphusAdapterResult(
                status: .degraded,
                context: context,
                errorSummary: Self.safeErrorSummary(
                    reason: "sisyphus_context_unavailable",
                    source: "sisyphus",
                    fileName: ".sisyphus",
                    error: nil
                )
            )
        }

        return SisyphusAdapterResult(status: .parsed, context: context, errorSummary: nil)
    }

    private func readBoulder(at boulderURL: URL) -> (boulder: RawSisyphusBoulder?, errorSummary: String?) {
        guard fileManager.fileExists(atPath: boulderURL.path) else {
            return (nil, nil)
        }

        do {
            let data = try Data(contentsOf: boulderURL)
            return (try Self.makeDecoder().decode(RawSisyphusBoulder.self, from: data), nil)
        } catch {
            return (
                nil,
                Self.safeErrorSummary(
                    reason: "sisyphus_boulder_unreadable_or_invalid",
                    source: "sisyphus",
                    fileName: boulderURL.lastPathComponent,
                    error: error
                )
            )
        }
    }

    private func readPlanContext(
        plansURL: URL,
        preferredPlanName: String?,
        fallbackTask: SisyphusTaskContext?,
        evidenceHints: [String]
    ) -> (planName: String?, currentTask: SisyphusTaskContext?) {
        guard directoryExists(at: plansURL),
              let planURLs = try? fileManager.contentsOfDirectory(
                at: plansURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
              ) else {
            return (preferredPlanName, fallbackTask)
        }

        for planURL in planURLs.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where planURL.pathExtension == "md" {
            guard let markdown = try? String(contentsOf: planURL, encoding: .utf8) else {
                continue
            }

            let planName = preferredPlanName ?? Self.extractPlanName(from: markdown)
            let task = Self.extractCurrentTask(from: markdown, evidenceHints: evidenceHints) ?? fallbackTask
            if planName != nil || task != nil {
                return (planName, task)
            }
        }

        return (preferredPlanName, fallbackTask)
    }

    private func readEvidenceHints(in sisyphusURL: URL) -> [String] {
        let evidenceURL = sisyphusURL.appendingPathComponent("evidence", isDirectory: true)
        guard directoryExists(at: evidenceURL),
              let urls = try? fileManager.contentsOfDirectory(
                at: evidenceURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
              ) else {
            return []
        }

        return urls
            .filter { $0.hasDirectoryPath == false }
            .map(\.lastPathComponent)
            .sorted()
    }

    private func directoryExists(at url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    private static func extractPlanName(from markdown: String) -> String? {
        markdown.split(separator: "\n", omittingEmptySubsequences: false)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .first { $0.hasPrefix("# ") }
            .map { String($0.dropFirst(2)).replacingOccurrences(of: " fixture excerpt", with: "") }
    }

    private static func extractCurrentTask(from markdown: String, evidenceHints: [String]) -> SisyphusTaskContext? {
        for line in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            let lineString = String(line).trimmingCharacters(in: .whitespaces)
            guard let match = lineString.firstMatch(of: #"^- \[( |x|X)\] (\d+)\. (.+)$"#) else {
                continue
            }

            let isCompleted = match[1].lowercased() == "x"
            return SisyphusTaskContext(
                number: Int(match[2]),
                title: match[3],
                statusHint: isCompleted ? .completed : .active,
                evidenceHints: evidenceHints
            )
        }

        return nil
    }

    private static func safeErrorSummary(reason: String, source: String, fileName: String, error: Error?) -> String {
        var parts = [
            reason,
            "source=\(source)",
            "file=\(fileName)"
        ]
        if let error {
            parts.append("error=\(String(describing: type(of: error)))")
        }
        return AuditRedactor.redact(parts.joined(separator: "; "))
    }

    private func degradedResult(
        projectRootURL: URL,
        reason: String,
        fileName: String,
        error: Error?
    ) -> SisyphusAdapterResult {
        SisyphusAdapterResult(
            status: .degraded,
            context: SisyphusPlanContext(
                projectRootPath: projectRootURL.path,
                planName: nil,
                currentTask: nil,
                roleHints: [:],
                evidenceHints: [],
                sourceConfidence: 0
            ),
            errorSummary: Self.safeErrorSummary(
                reason: reason,
                source: "sisyphus",
                fileName: fileName,
                error: error
            )
        )
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

private struct RawSisyphusBoulder: Decodable {
    let planName: String?
    let parentSessionId: String?
    let activeChildSessionIds: [String]?
    let currentTask: SisyphusTaskContext?

    enum CodingKeys: String, CodingKey {
        case planName = "plan_name"
        case parentSessionId = "parent_session_id"
        case activeChildSessionIds = "active_child_session_ids"
        case currentTask = "current_task"
    }

    var roleHints: [SessionId: SessionRole] {
        var hints: [SessionId: SessionRole] = [:]
        if let parentSessionId {
            hints[SessionId(rawValue: parentSessionId)] = .parent
        }
        for childSessionId in activeChildSessionIds ?? [] {
            hints[SessionId(rawValue: childSessionId)] = .child
        }
        return hints
    }
}

public extension SisyphusTaskContext {
    enum CodingKeys: String, CodingKey {
        case number
        case title
        case status
        case statusHint
        case evidenceHints
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        number = try container.decodeIfPresent(Int.self, forKey: .number)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        evidenceHints = try container.decodeIfPresent([String].self, forKey: .evidenceHints) ?? []

        if let statusHint = try container.decodeIfPresent(SessionStatus.self, forKey: .statusHint) {
            self.statusHint = statusHint
        } else {
            statusHint = Self.statusHint(from: try container.decodeIfPresent(String.self, forKey: .status))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(number, forKey: .number)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encode(statusHint, forKey: .statusHint)
        try container.encode(evidenceHints, forKey: .evidenceHints)
    }

    static func statusHint(from value: String?) -> SessionStatus {
        switch value?.lowercased() {
        case "active", "running", "in_progress", "in-progress":
            return .active
        case "idle":
            return .idle
        case "blocked":
            return .blocked
        case "stale":
            return .stale
        case "completed", "complete", "done":
            return .completed
        case "degraded":
            return .degraded
        default:
            return .discovered
        }
    }
}

private extension String {
    func firstMatch(of pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(startIndex..<endIndex, in: self)
        guard let match = regex.firstMatch(in: self, range: range) else { return nil }

        return (0..<match.numberOfRanges).compactMap { index in
            guard let range = Range(match.range(at: index), in: self) else { return nil }
            return String(self[range])
        }
    }
}

public struct Thresholds: Codable, Equatable, Sendable {
    public var idleThresholdMinutes: Int
    public var suspectThresholdMinutes: Int
    public var staleThresholdMinutes: Int

    public init(
        idleThresholdMinutes: Int = 5,
        suspectThresholdMinutes: Int = 15,
        staleThresholdMinutes: Int = 30
    ) {
        self.idleThresholdMinutes = idleThresholdMinutes
        self.suspectThresholdMinutes = suspectThresholdMinutes
        self.staleThresholdMinutes = staleThresholdMinutes
    }

    public static let `default` = Thresholds()
}

public enum WatchtowerAppearance: String, Codable, CaseIterable, Equatable, Sendable {
    case system
    case light
    case dark
}

public enum WatchtowerAccentColor: String, Codable, Equatable, Sendable {
    case cyan
}

public enum TerminalPreference: String, Codable, CaseIterable, Equatable, Sendable {
    case terminal
    case iTerm2
    case wezTerm
    case tmuxFirst
}

public enum MenuBarDisplayMode: String, Codable, CaseIterable, Equatable, Sendable {
    case iconOnly
    case iconWithIssueCount
}

public enum TmuxNamingRule: String, Codable, CaseIterable, Equatable, Sendable {
    case reuseDiscoveredPane
    case shortSessionId
    case projectAndSession
}

public enum UnknownTerminalBehavior: String, Codable, CaseIterable, Equatable, Sendable {
    case copyCommand
    case openNewTerminal
    case showDetailsOnly
}

public enum ChildAutoRelaunchPolicy: String, Codable, CaseIterable, Equatable, Sendable {
    case off
    case whitelistOnly
    case allAllowed
}

public enum ParentRecoveryPolicy: String, Codable, CaseIterable, Equatable, Sendable {
    case remindOnly
    case askBeforeRecover
    case allowWhitelistedSemiAutomatic
}

public enum NotificationLevel: String, Codable, CaseIterable, Equatable, Sendable {
    case quiet
    case standard
    case detailed
}

public enum WatchtowerNotificationType: String, Codable, CaseIterable, Equatable, Sendable {
    case stale
    case recovered
    case needsHuman
    case takeoverFailed
}

public struct DoNotDisturbSchedule: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var startTime: String
    public var endTime: String

    public init(enabled: Bool = false, startTime: String = "22:00", endTime: String = "08:00") {
        self.enabled = enabled
        self.startTime = startTime
        self.endTime = endTime
    }

    public static let disabled = DoNotDisturbSchedule()
}

public struct WatchtowerSettings: Codable, Equatable, Sendable {
    public var language: String
    public var appearance: WatchtowerAppearance
    public var accentColor: WatchtowerAccentColor
    public var compactMode: Bool
    public var menuBarDisplayMode: MenuBarDisplayMode
    public var projectScope: ProjectScope
    public var automaticProjectDiscovery: Bool
    public var terminalPreference: TerminalPreference
    public var tmuxNamingRule: TmuxNamingRule
    public var unknownTerminalBehavior: UnknownTerminalBehavior
    public var thresholds: Thresholds
    public var childAutoDiagnose: Bool
    public var childAutoRelaunchPolicy: ChildAutoRelaunchPolicy
    public var childMaxRetries: Int
    public var parentRecoveryPolicy: ParentRecoveryPolicy
    public var parentTakeoverRequiresConfirmation: Bool
    public var notificationLevel: NotificationLevel
    public var notificationTypes: [WatchtowerNotificationType]
    public var doNotDisturb: DoNotDisturbSchedule
    public var auditRetentionDays: Int
    public var diagnosticExportEnabled: Bool
    public var historyCleanupEnabled: Bool
    public var lanDashboardEnabled: Bool
    public var lanBindAddress: String
    public var lanTokenEnabled: Bool

    public init(
        language: String = "zh-CN",
        appearance: WatchtowerAppearance = .system,
        accentColor: WatchtowerAccentColor = .cyan,
        compactMode: Bool = false,
        menuBarDisplayMode: MenuBarDisplayMode = .iconOnly,
        projectScope: ProjectScope = .empty,
        automaticProjectDiscovery: Bool = true,
        terminalPreference: TerminalPreference = .tmuxFirst,
        tmuxNamingRule: TmuxNamingRule = .reuseDiscoveredPane,
        unknownTerminalBehavior: UnknownTerminalBehavior = .copyCommand,
        thresholds: Thresholds = .default,
        childAutoDiagnose: Bool = false,
        childAutoRelaunchPolicy: ChildAutoRelaunchPolicy = .off,
        childMaxRetries: Int = 1,
        parentRecoveryPolicy: ParentRecoveryPolicy = .remindOnly,
        parentTakeoverRequiresConfirmation: Bool = true,
        notificationLevel: NotificationLevel = .standard,
        notificationTypes: [WatchtowerNotificationType] = WatchtowerNotificationType.allCases,
        doNotDisturb: DoNotDisturbSchedule = .disabled,
        auditRetentionDays: Int = 14,
        diagnosticExportEnabled: Bool = true,
        historyCleanupEnabled: Bool = true,
        lanDashboardEnabled: Bool = false,
        lanBindAddress: String = "127.0.0.1",
        lanTokenEnabled: Bool = true
    ) {
        self.language = language
        self.appearance = appearance
        self.accentColor = accentColor
        self.compactMode = compactMode
        self.menuBarDisplayMode = menuBarDisplayMode
        self.projectScope = projectScope
        self.automaticProjectDiscovery = automaticProjectDiscovery
        self.terminalPreference = terminalPreference
        self.tmuxNamingRule = tmuxNamingRule
        self.unknownTerminalBehavior = unknownTerminalBehavior
        self.thresholds = thresholds
        self.childAutoDiagnose = childAutoDiagnose
        self.childAutoRelaunchPolicy = childAutoRelaunchPolicy
        self.childMaxRetries = childMaxRetries
        self.parentRecoveryPolicy = parentRecoveryPolicy
        self.parentTakeoverRequiresConfirmation = parentTakeoverRequiresConfirmation
        self.notificationLevel = notificationLevel
        self.notificationTypes = notificationTypes
        self.doNotDisturb = doNotDisturb
        self.auditRetentionDays = auditRetentionDays
        self.diagnosticExportEnabled = diagnosticExportEnabled
        self.historyCleanupEnabled = historyCleanupEnabled
        self.lanDashboardEnabled = lanDashboardEnabled
        self.lanBindAddress = lanBindAddress
        self.lanTokenEnabled = lanTokenEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case language
        case appearance
        case accentColor
        case compactMode
        case menuBarDisplayMode
        case projectScope
        case automaticProjectDiscovery
        case terminalPreference
        case tmuxNamingRule
        case unknownTerminalBehavior
        case thresholds
        case childAutoDiagnose
        case childAutoRelaunchPolicy
        case childMaxRetries
        case parentRecoveryPolicy
        case parentTakeoverRequiresConfirmation
        case notificationLevel
        case notificationTypes
        case doNotDisturb
        case auditRetentionDays
        case diagnosticExportEnabled
        case historyCleanupEnabled
        case lanDashboardEnabled
        case lanBindAddress
        case lanTokenEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = WatchtowerSettings.default
        language = try container.decodeIfPresent(String.self, forKey: .language) ?? defaults.language
        appearance = try container.decodeIfPresent(WatchtowerAppearance.self, forKey: .appearance) ?? defaults.appearance
        accentColor = try container.decodeIfPresent(WatchtowerAccentColor.self, forKey: .accentColor) ?? defaults.accentColor
        compactMode = try container.decodeIfPresent(Bool.self, forKey: .compactMode) ?? defaults.compactMode
        menuBarDisplayMode = try container.decodeIfPresent(MenuBarDisplayMode.self, forKey: .menuBarDisplayMode) ?? defaults.menuBarDisplayMode
        projectScope = try container.decodeIfPresent(ProjectScope.self, forKey: .projectScope) ?? defaults.projectScope
        automaticProjectDiscovery = try container.decodeIfPresent(Bool.self, forKey: .automaticProjectDiscovery) ?? defaults.automaticProjectDiscovery
        terminalPreference = try container.decodeIfPresent(TerminalPreference.self, forKey: .terminalPreference) ?? defaults.terminalPreference
        tmuxNamingRule = try container.decodeIfPresent(TmuxNamingRule.self, forKey: .tmuxNamingRule) ?? defaults.tmuxNamingRule
        unknownTerminalBehavior = try container.decodeIfPresent(UnknownTerminalBehavior.self, forKey: .unknownTerminalBehavior) ?? defaults.unknownTerminalBehavior
        thresholds = try container.decodeIfPresent(Thresholds.self, forKey: .thresholds) ?? defaults.thresholds
        childAutoDiagnose = try container.decodeIfPresent(Bool.self, forKey: .childAutoDiagnose) ?? defaults.childAutoDiagnose
        childAutoRelaunchPolicy = try container.decodeIfPresent(ChildAutoRelaunchPolicy.self, forKey: .childAutoRelaunchPolicy) ?? defaults.childAutoRelaunchPolicy
        childMaxRetries = try container.decodeIfPresent(Int.self, forKey: .childMaxRetries) ?? defaults.childMaxRetries
        parentRecoveryPolicy = try container.decodeIfPresent(ParentRecoveryPolicy.self, forKey: .parentRecoveryPolicy) ?? defaults.parentRecoveryPolicy
        parentTakeoverRequiresConfirmation = try container.decodeIfPresent(Bool.self, forKey: .parentTakeoverRequiresConfirmation) ?? defaults.parentTakeoverRequiresConfirmation
        notificationLevel = try container.decodeIfPresent(NotificationLevel.self, forKey: .notificationLevel) ?? defaults.notificationLevel
        notificationTypes = try container.decodeIfPresent([WatchtowerNotificationType].self, forKey: .notificationTypes) ?? defaults.notificationTypes
        doNotDisturb = try container.decodeIfPresent(DoNotDisturbSchedule.self, forKey: .doNotDisturb) ?? defaults.doNotDisturb
        auditRetentionDays = try container.decodeIfPresent(Int.self, forKey: .auditRetentionDays) ?? defaults.auditRetentionDays
        diagnosticExportEnabled = try container.decodeIfPresent(Bool.self, forKey: .diagnosticExportEnabled) ?? defaults.diagnosticExportEnabled
        historyCleanupEnabled = try container.decodeIfPresent(Bool.self, forKey: .historyCleanupEnabled) ?? defaults.historyCleanupEnabled
        lanDashboardEnabled = try container.decodeIfPresent(Bool.self, forKey: .lanDashboardEnabled) ?? defaults.lanDashboardEnabled
        lanBindAddress = try container.decodeIfPresent(String.self, forKey: .lanBindAddress) ?? defaults.lanBindAddress
        lanTokenEnabled = try container.decodeIfPresent(Bool.self, forKey: .lanTokenEnabled) ?? defaults.lanTokenEnabled
    }

    public static let `default` = WatchtowerSettings()

    public func shouldNotify(type: WatchtowerNotificationType, at time: String? = nil) -> Bool {
        guard notificationLevel != .quiet, notificationTypes.contains(type) else { return false }
        guard doNotDisturb.enabled, let time else { return true }
        return Self.timeInRange(time, start: doNotDisturb.startTime, end: doNotDisturb.endTime) == false
    }

    private static func timeInRange(_ value: String, start: String, end: String) -> Bool {
        guard let valueMinutes = minutes(value), let startMinutes = minutes(start), let endMinutes = minutes(end) else {
            return false
        }
        if startMinutes <= endMinutes {
            return valueMinutes >= startMinutes && valueMinutes < endMinutes
        }
        return valueMinutes >= startMinutes || valueMinutes < endMinutes
    }

    private static func minutes(_ value: String) -> Int? {
        let parts = value.split(separator: ":", maxSplits: 1).compactMap { Int($0) }
        guard parts.count == 2, (0...23).contains(parts[0]), (0...59).contains(parts[1]) else { return nil }
        return parts[0] * 60 + parts[1]
    }
}

public enum SessionStateEvidencePriority: Int, Codable, CaseIterable, Equatable, Sendable {
    case opencodeRecentActivity = 1
    case sisyphusPlanState = 2
    case sisyphusEvidence = 3
    case tmuxProcessState = 4
    case terminalOutputHint = 5
    case degradedSource = 6
}

public struct SessionTerminalOutputHint: Codable, Equatable, Sendable {
    public let sessionId: SessionId
    public let text: String
    public let observedAt: Date?

    public init(sessionId: SessionId, text: String, observedAt: Date? = nil) {
        self.sessionId = sessionId
        self.text = text
        self.observedAt = observedAt
    }
}

public struct SessionStateEngineInput: Equatable, Sendable {
    public let sessionId: SessionId
    public let userAlias: String?
    public let opencodeResults: [OpenCodeSessionSourceResult]
    public let sisyphusResult: SisyphusAdapterResult?
    public let terminalResult: TerminalSourceAdapterResult?
    public let terminalOutputHints: [SessionTerminalOutputHint]

    public init(
        sessionId: SessionId,
        userAlias: String? = nil,
        opencodeResults: [OpenCodeSessionSourceResult] = [],
        sisyphusResult: SisyphusAdapterResult? = nil,
        terminalResult: TerminalSourceAdapterResult? = nil,
        terminalOutputHints: [SessionTerminalOutputHint] = []
    ) {
        self.sessionId = sessionId
        self.userAlias = userAlias
        self.opencodeResults = opencodeResults
        self.sisyphusResult = sisyphusResult
        self.terminalResult = terminalResult
        self.terminalOutputHints = terminalOutputHints
    }
}

public struct SessionStateEngineResult: Codable, Equatable, Sendable {
    public let session: WatchtowerSession
    public let statusLabelZhCN: String
    public let reasonZhCN: String
    public let priority: SessionStateEvidencePriority

    public init(
        session: WatchtowerSession,
        statusLabelZhCN: String,
        reasonZhCN: String,
        priority: SessionStateEvidencePriority
    ) {
        self.session = session
        self.statusLabelZhCN = statusLabelZhCN
        self.reasonZhCN = reasonZhCN
        self.priority = priority
    }
}

public final class SessionStateEngine: @unchecked Sendable {
    private let settings: WatchtowerSettings
    private let now: Date

    public init(settings: WatchtowerSettings = .default, now: Date = Date()) {
        self.settings = settings
        self.now = now
    }

    public func evaluate(_ input: SessionStateEngineInput) -> SessionStateEngineResult {
        let opencode = input.opencodeResults.compactMap(\.session).first { $0.id == input.sessionId }
        let sisyphus = input.sisyphusResult
        let terminalAttachment = input.terminalResult?.attachment(for: input.sessionId)
        let terminalHint = input.terminalOutputHints.first { $0.sessionId == input.sessionId }

        let role = resolvedRole(opencode: opencode, sisyphus: sisyphus, sessionId: input.sessionId, terminalAttachment: terminalAttachment)
        let terminalSource = opencode?.terminalInfo?.source ?? terminalAttachment?.terminalSource ?? .unknown
        let projectPath = opencode?.projectPath ?? terminalAttachment?.projectPath ?? sisyphus?.context.projectRootPath
        let lastActivityAt = opencode?.lastActivityAt ?? terminalHint?.observedAt
        let displayName = displayName(
            sessionId: input.sessionId,
            userAlias: input.userAlias,
            opencode: opencode,
            sisyphus: sisyphus,
            projectPath: projectPath
        )

        let decision = decide(
            sessionId: input.sessionId,
            role: role,
            opencode: opencode,
            opencodeResults: input.opencodeResults,
            sisyphus: sisyphus,
            terminalAttachment: terminalAttachment,
            terminalHint: terminalHint
        )

        let evidence = evidenceItems(
            decision: decision,
            opencode: opencode,
            sisyphus: sisyphus,
            terminalAttachment: terminalAttachment,
            terminalHint: terminalHint
        )

        let session = WatchtowerSession(
            id: input.sessionId,
            role: role,
            status: decision.status,
            terminalSource: terminalSource,
            projectPath: projectPath,
            displayName: displayName,
            lastActivityAt: lastActivityAt,
            evidence: evidence
        )

        return SessionStateEngineResult(
            session: session,
            statusLabelZhCN: Self.label(for: decision.status),
            reasonZhCN: decision.reasonZhCN,
            priority: decision.priority
        )
    }

    private struct Decision: Equatable {
        let status: SessionStatus
        let priority: SessionStateEvidencePriority
        let reasonZhCN: String
        let observedAt: Date?
        let confidence: Double
    }

    private func decide(
        sessionId: SessionId,
        role: SessionRole,
        opencode: OpenCodeSessionSnapshot?,
        opencodeResults: [OpenCodeSessionSourceResult],
        sisyphus: SisyphusAdapterResult?,
        terminalAttachment: TerminalSessionAttachment?,
        terminalHint: SessionTerminalOutputHint?
    ) -> Decision {
        if let opencode {
            return opencodeDecision(opencode)
        }

        if let planDecision = sisyphusPlanDecision(sisyphus, sessionId: sessionId) {
            return planDecision
        }

        if let evidenceDecision = sisyphusEvidenceDecision(sisyphus) {
            return evidenceDecision
        }

        if let terminalDecision = tmuxProcessDecision(terminalAttachment, role: role) {
            return terminalDecision
        }

        if let hintDecision = terminalOutputDecision(terminalHint) {
            return hintDecision
        }

        if let degradedDecision = degradedDecision(opencodeResults: opencodeResults, sisyphus: sisyphus) {
            return degradedDecision
        }

        return Decision(
            status: .discovered,
            priority: .degradedSource,
            reasonZhCN: "已发现会话，但还没有足够来源判断状态。",
            observedAt: nil,
            confidence: 0.2
        )
    }

    private func opencodeDecision(_ snapshot: OpenCodeSessionSnapshot) -> Decision {
        if let explicit = explicitDecision(
            status: snapshot.statusHint,
            priority: .opencodeRecentActivity,
            observedAt: snapshot.lastActivityAt,
            confidence: snapshot.rawSourceConfidence,
            sourceName: "OpenCode"
        ) {
            return explicit
        }

        if let lastActivityAt = snapshot.lastActivityAt {
            let status = statusByAge(since: lastActivityAt)
            return Decision(
                status: status,
                priority: .opencodeRecentActivity,
                reasonZhCN: ageReason(status: status, sourceName: "OpenCode", observedAt: lastActivityAt),
                observedAt: lastActivityAt,
                confidence: snapshot.rawSourceConfidence
            )
        }

        return Decision(
            status: snapshot.statusHint == .discovered ? .active : snapshot.statusHint,
            priority: .opencodeRecentActivity,
            reasonZhCN: "OpenCode 有会话记录，但缺少可用活动时间。",
            observedAt: nil,
            confidence: snapshot.rawSourceConfidence
        )
    }

    private func sisyphusPlanDecision(_ result: SisyphusAdapterResult?, sessionId: SessionId) -> Decision? {
        guard let result, result.status == .parsed else { return nil }
        if let role = result.context.roleHints[sessionId], role == .child || role == .parent {
            let status = result.context.currentTask?.statusHint ?? .discovered
            if let explicit = explicitDecision(
                status: status,
                priority: .sisyphusPlanState,
                observedAt: nil,
                confidence: result.context.sourceConfidence,
                sourceName: "Sisyphus 计划"
            ) {
                return explicit
            }
            if status == .active || status == .discovered {
                return Decision(
                    status: .active,
                    priority: .sisyphusPlanState,
                    reasonZhCN: "Sisyphus 计划仍将这个会话列为当前工作。",
                    observedAt: nil,
                    confidence: result.context.sourceConfidence
                )
            }
        }
        return nil
    }

    private func sisyphusEvidenceDecision(_ result: SisyphusAdapterResult?) -> Decision? {
        guard let result, result.context.evidenceHints.isEmpty == false else { return nil }
        let combinedHints = result.context.evidenceHints.joined(separator: " ").lowercased()
        let status: SessionStatus = combinedHints.contains("complete") || combinedHints.contains("done")
            ? .completed
            : .idle
        return Decision(
            status: status,
            priority: .sisyphusEvidence,
            reasonZhCN: status == .completed
                ? "Sisyphus evidence 已记录完成证据。"
                : "Sisyphus evidence 有更新记录，但没有完成标记。",
            observedAt: nil,
            confidence: result.context.sourceConfidence
        )
    }

    private func tmuxProcessDecision(_ attachment: TerminalSessionAttachment?, role: SessionRole) -> Decision? {
        guard let attachment else { return nil }
        let processState = attachment.process.state.lowercased()
        let tmuxStatus = attachment.tmuxPane?.status?.lowercased()

        if attachment.process.activeWriteRisk || tmuxStatus == "active" || processState.contains("run") || processState == "s" {
            return Decision(
                status: .active,
                priority: .tmuxProcessState,
                reasonZhCN: "tmux 或进程仍显示会话在运行。",
                observedAt: nil,
                confidence: 0.75
            )
        }

        if role == .child && (processState.contains("exit") || processState.contains("done")) {
            return Decision(
                status: .orphaned,
                priority: .tmuxProcessState,
                reasonZhCN: "子会话记录存在，但对应进程已经不可见或退出。",
                observedAt: nil,
                confidence: 0.7
            )
        }

        if tmuxStatus == "stale" {
            return Decision(
                status: .suspect,
                priority: .tmuxProcessState,
                reasonZhCN: "tmux pane 标记为停滞，先按疑似卡住处理。",
                observedAt: nil,
                confidence: 0.65
            )
        }

        return nil
    }

    private func terminalOutputDecision(_ hint: SessionTerminalOutputHint?) -> Decision? {
        guard let hint else { return nil }
        let lowered = hint.text.lowercased()
        let status: SessionStatus
        let reason: String

        if lowered.contains("permission") || lowered.contains("confirm") || lowered.contains("等待") || lowered.contains("确认") {
            status = .needsHuman
            reason = "终端输出提示需要你确认。"
        } else if lowered.contains("blocked") || lowered.contains("hook") || lowered.contains("选择") {
            status = .blocked
            reason = "终端输出显示可能在等待输入或 hook。"
        } else if lowered.contains("complete") || lowered.contains("done") || lowered.contains("完成") {
            status = .completed
            reason = "终端输出显示任务可能已经完成。"
        } else if lowered.contains("retry") || lowered.contains("重试") || lowered.contains("timeout") {
            status = .suspect
            reason = "终端输出出现重试迹象，先标记为疑似卡住。"
        } else {
            status = hint.observedAt.map(statusByAge) ?? .idle
            reason = hint.observedAt.map { ageReason(status: status, sourceName: "终端输出", observedAt: $0) }
                ?? "只有终端输出线索，先保守标记为空闲。"
        }

        return Decision(
            status: status,
            priority: .terminalOutputHint,
            reasonZhCN: reason,
            observedAt: hint.observedAt,
            confidence: 0.45
        )
    }

    private func degradedDecision(
        opencodeResults: [OpenCodeSessionSourceResult],
        sisyphus: SisyphusAdapterResult?
    ) -> Decision? {
        if opencodeResults.contains(where: { $0.status == .degraded }) || sisyphus?.status == .degraded {
            return Decision(
                status: .degraded,
                priority: .degradedSource,
                reasonZhCN: "部分状态来源不可读，先显示降级结果。",
                observedAt: nil,
                confidence: 0.25
            )
        }
        return nil
    }

    private func explicitDecision(
        status: SessionStatus,
        priority: SessionStateEvidencePriority,
        observedAt: Date?,
        confidence: Double,
        sourceName: String
    ) -> Decision? {
        switch status {
        case .blocked, .completed, .needsHuman, .degraded, .orphaned:
            return Decision(
                status: status,
                priority: priority,
                reasonZhCN: explicitReason(status: status, sourceName: sourceName),
                observedAt: observedAt,
                confidence: confidence
            )
        case .stale:
            if let observedAt {
                return Decision(
                    status: statusByAge(since: observedAt),
                    priority: priority,
                    reasonZhCN: ageReason(status: statusByAge(since: observedAt), sourceName: sourceName, observedAt: observedAt),
                    observedAt: observedAt,
                    confidence: confidence
                )
            }
            return Decision(
                status: .stale,
                priority: priority,
                reasonZhCN: explicitReason(status: .stale, sourceName: sourceName),
                observedAt: observedAt,
                confidence: confidence
            )
        case .recovering, .takenOver, .discovered, .active, .idle, .suspect:
            return nil
        }
    }

    private func statusByAge(since date: Date) -> SessionStatus {
        let ageMinutes = now.timeIntervalSince(date) / 60
        let thresholds = settings.thresholds
        if ageMinutes <= Double(thresholds.idleThresholdMinutes) {
            return .active
        }
        if ageMinutes <= Double(thresholds.suspectThresholdMinutes) {
            return .idle
        }
        if ageMinutes <= Double(thresholds.staleThresholdMinutes) {
            return .suspect
        }
        return .stale
    }

    private func ageReason(status: SessionStatus, sourceName: String, observedAt: Date) -> String {
        let minutes = max(0, Int(now.timeIntervalSince(observedAt) / 60))
        switch status {
        case .active:
            return "\(sourceName) 最近 \(minutes) 分钟内有新动作。"
        case .idle:
            return "\(sourceName) 已 \(minutes) 分钟没有新动作，仍在合理范围。"
        case .suspect:
            return "\(sourceName) 已 \(minutes) 分钟没有新动作，先标记为疑似卡住。"
        case .stale:
            return "\(sourceName) 已 \(minutes) 分钟没有新动作，超过设置阈值。"
        default:
            return explicitReason(status: status, sourceName: sourceName)
        }
    }

    private func explicitReason(status: SessionStatus, sourceName: String) -> String {
        switch status {
        case .active:
            return "\(sourceName) 显示会话正在运行。"
        case .idle:
            return "\(sourceName) 显示会话暂时空闲。"
        case .suspect:
            return "\(sourceName) 显示会话疑似卡住。"
        case .blocked:
            return "\(sourceName) 显示正在等待输入或确认。"
        case .stale:
            return "\(sourceName) 显示会话已超过停滞阈值。"
        case .orphaned:
            return "\(sourceName) 显示子会话存在，但主会话不可见或已退出。"
        case .completed:
            return "\(sourceName) 显示任务已经完成。"
        case .needsHuman:
            return "\(sourceName) 显示需要你确认后才能继续。"
        case .degraded:
            return "\(sourceName) 来源不可读，先显示降级结果。"
        case .discovered:
            return "已发现会话，但归属还不完整。"
        case .recovering:
            return "正在诊断或恢复这个会话。"
        case .takenOver:
            return "已通过接管方式恢复这个会话。"
        }
    }

    private func resolvedRole(
        opencode: OpenCodeSessionSnapshot?,
        sisyphus: SisyphusAdapterResult?,
        sessionId: SessionId,
        terminalAttachment: TerminalSessionAttachment?
    ) -> SessionRole {
        if let role = opencode?.roleHint, role != .unknown {
            return role
        }
        if let role = sisyphus?.context.roleHints[sessionId] {
            return role
        }
        if terminalAttachment != nil {
            return .standalone
        }
        return .unknown
    }

    private func displayName(
        sessionId: SessionId,
        userAlias: String?,
        opencode: OpenCodeSessionSnapshot?,
        sisyphus: SisyphusAdapterResult?,
        projectPath: String?
    ) -> String {
        if let value = clean(userAlias) { return value }
        if let value = clean(opencode?.title) { return value }
        if let value = clean(sisyphus?.context.planName) { return value }
        if let value = clean(sisyphus?.context.currentTask?.title) { return value }
        if let value = clean(opencode?.projectName) { return value }
        if let projectPath, let value = clean(URL(fileURLWithPath: projectPath).lastPathComponent) { return value }
        return shortSessionId(sessionId)
    }

    private func clean(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.isEmpty == false else {
            return nil
        }
        return trimmed
    }

    private func shortSessionId(_ sessionId: SessionId) -> String {
        String(sessionId.rawValue.prefix(12))
    }

    private func evidenceItems(
        decision: Decision,
        opencode: OpenCodeSessionSnapshot?,
        sisyphus: SisyphusAdapterResult?,
        terminalAttachment: TerminalSessionAttachment?,
        terminalHint: SessionTerminalOutputHint?
    ) -> [EvidenceItem] {
        let observedAt = decision.observedAt ?? now
        return [
            EvidenceItem(
                source: evidenceSource(for: decision.priority),
                summary: decision.reasonZhCN,
                observedAt: observedAt,
                confidence: decision.confidence
            )
        ] + supportingEvidence(opencode: opencode, sisyphus: sisyphus, terminalAttachment: terminalAttachment, terminalHint: terminalHint)
    }

    private func supportingEvidence(
        opencode: OpenCodeSessionSnapshot?,
        sisyphus: SisyphusAdapterResult?,
        terminalAttachment: TerminalSessionAttachment?,
        terminalHint: SessionTerminalOutputHint?
    ) -> [EvidenceItem] {
        var items: [EvidenceItem] = []
        if let opencode {
            items.append(EvidenceItem(source: .opencode, summary: "OpenCode 会话元数据可用。", observedAt: opencode.lastActivityAt ?? now, confidence: opencode.rawSourceConfidence))
        }
        if let sisyphus {
            items.append(EvidenceItem(source: .sisyphus, summary: "Sisyphus 计划上下文可用。", observedAt: now, confidence: sisyphus.context.sourceConfidence))
        }
        if terminalAttachment?.tmuxPane != nil {
            items.append(EvidenceItem(source: .tmux, summary: "tmux pane 可见。", observedAt: now, confidence: 0.7))
        }
        if terminalAttachment?.process.pid != nil {
            items.append(EvidenceItem(source: .process, summary: "进程快照可用。", observedAt: now, confidence: 0.7))
        }
        if let terminalHint {
            items.append(EvidenceItem(source: .terminalOutput, summary: "终端输出线索可用。", observedAt: terminalHint.observedAt ?? now, confidence: 0.45))
        }
        return items
    }

    private func evidenceSource(for priority: SessionStateEvidencePriority) -> EvidenceSource {
        switch priority {
        case .opencodeRecentActivity:
            return .opencode
        case .sisyphusPlanState:
            return .sisyphus
        case .sisyphusEvidence:
            return .evidence
        case .tmuxProcessState:
            return .process
        case .terminalOutputHint:
            return .terminalOutput
        case .degradedSource:
            return .unknown
        }
    }

    public static func label(for status: SessionStatus) -> String {
        switch status {
        case .discovered:
            return "已发现"
        case .active:
            return "运行中"
        case .idle:
            return "空闲"
        case .suspect:
            return "疑似卡住"
        case .blocked:
            return "等待处理"
        case .stale:
            return "已停滞"
        case .orphaned:
            return "主会话不可见"
        case .recovering:
            return "恢复中"
        case .takenOver:
            return "已接管"
        case .completed:
            return "已完成"
        case .needsHuman:
            return "需要你确认"
        case .degraded:
            return "信息不完整"
        }
    }
}

public struct WatchdogRefreshSnapshot: Codable, Equatable, Sendable {
    public let evaluatedAt: Date
    public let settings: WatchtowerSettings
    public let results: [SessionStateEngineResult]
    public let nextRefreshIntervalSeconds: Int
    public let thresholdSummaryZhCN: String

    public init(
        evaluatedAt: Date,
        settings: WatchtowerSettings,
        results: [SessionStateEngineResult],
        nextRefreshIntervalSeconds: Int,
        thresholdSummaryZhCN: String
    ) {
        self.evaluatedAt = evaluatedAt
        self.settings = settings
        self.results = results
        self.nextRefreshIntervalSeconds = nextRefreshIntervalSeconds
        self.thresholdSummaryZhCN = thresholdSummaryZhCN
    }
}

public final class WatchdogRefreshLoop: @unchecked Sendable {
    private let settings: WatchtowerSettings

    public init(settings: WatchtowerSettings = .default) {
        self.settings = settings
    }

    public func refresh(inputs: [SessionStateEngineInput], now: Date = Date()) -> WatchdogRefreshSnapshot {
        let engine = SessionStateEngine(settings: settings, now: now)
        let results = inputs.map { engine.evaluate($0) }

        return WatchdogRefreshSnapshot(
            evaluatedAt: now,
            settings: settings,
            results: results,
            nextRefreshIntervalSeconds: Self.nextRefreshIntervalSeconds(settings: settings),
            thresholdSummaryZhCN: Self.thresholdSummary(settings: settings)
        )
    }

    public static func nextRefreshIntervalSeconds(settings: WatchtowerSettings) -> Int {
        let idleSeconds = max(settings.thresholds.idleThresholdMinutes, 1) * 60
        return min(max(idleSeconds / 3, 15), 300)
    }

    public static func thresholdSummary(settings: WatchtowerSettings) -> String {
        "空闲 \(settings.thresholds.idleThresholdMinutes) 分钟 · 疑似 \(settings.thresholds.suspectThresholdMinutes) 分钟 · 停滞 \(settings.thresholds.staleThresholdMinutes) 分钟"
    }
}

public struct SettingsRecoveryNotice: Codable, Equatable, Sendable {
    public let reason: String
    public let settingsPath: String

    public init(reason: String, settingsPath: String) {
        self.reason = reason
        self.settingsPath = settingsPath
    }
}

public struct SettingsLoadResult: Equatable, Sendable {
    public let settings: WatchtowerSettings
    public let recoveryNotice: SettingsRecoveryNotice?

    public init(settings: WatchtowerSettings, recoveryNotice: SettingsRecoveryNotice?) {
        self.settings = settings
        self.recoveryNotice = recoveryNotice
    }
}

public final class WatchtowerSettingsStore: @unchecked Sendable {
    public let fileManager: FileManager
    public let storageRoot: URL

    public var settingsFileURL: URL {
        storageRoot.appendingPathComponent("settings.json", isDirectory: false)
    }

    public init(fileManager: FileManager = .default, storageRoot: URL? = nil) {
        self.fileManager = fileManager
        self.storageRoot = storageRoot ?? Self.defaultStorageRoot(fileManager: fileManager)
    }

    public static func defaultStorageRoot(fileManager: FileManager = .default) -> URL {
        if let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            return applicationSupport.appendingPathComponent("Watchtower", isDirectory: true)
        }

        return fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("Watchtower", isDirectory: true)
    }

    public func load() -> SettingsLoadResult {
        guard fileManager.fileExists(atPath: settingsFileURL.path) else {
            return SettingsLoadResult(settings: .default, recoveryNotice: nil)
        }

        do {
            let data = try Data(contentsOf: settingsFileURL)
            let settings = try Self.makeDecoder().decode(WatchtowerSettings.self, from: data)
            return SettingsLoadResult(settings: settings, recoveryNotice: nil)
        } catch {
            return SettingsLoadResult(
                settings: .default,
                recoveryNotice: SettingsRecoveryNotice(
                    reason: "settings_json_unreadable_or_invalid",
                    settingsPath: settingsFileURL.path
                )
            )
        }
    }

    public func save(_ settings: WatchtowerSettings) throws {
        try fileManager.createDirectory(at: storageRoot, withIntermediateDirectories: true)
        let data = try Self.makeEncoder().encode(settings)
        try data.write(to: settingsFileURL, options: [.atomic])
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

public enum WatchtowerCommandValidationError: Error, Equatable, Sendable {
    case emptyExecutable
    case unknownExecutable(String)
    case shellExecutableRejected(String)
    case unsafeArgument(String)
    case invalidSessionId(String)
    case invalidProjectPath(String)
    case parentTakeoverRequiresApproval
    case parentTakeoverBlockedByActiveWriteRisk
}

public enum WatchtowerCommandExecutable: String, Codable, CaseIterable, Equatable, Sendable {
    case opencode
    case tmux
    case open
}

public enum WatchtowerCommandKind: String, Codable, Equatable, Sendable {
    case copyRecoveryCommand = "copy_recovery_command"
    case openApplication = "open_application"
    case tmuxList = "tmux_list"
    case tmuxAttach = "tmux_attach"
    case tmuxNewWindow = "tmux_new_window"
    case terminalFocusRequest = "terminal_focus_request"
    case readOnlyDiagnostic = "read_only_diagnostic"
    case parentTakeover = "parent_takeover"
}

public struct WatchtowerCommand: Codable, Equatable, Sendable {
    public let kind: WatchtowerCommandKind
    public let argv: [String]
    public let display: String
    public let copiesToClipboard: Bool
    public let requiresUserApproval: Bool

    public init(
        kind: WatchtowerCommandKind,
        argv: [String],
        display: String? = nil,
        copiesToClipboard: Bool = false,
        requiresUserApproval: Bool = false
    ) throws {
        try WatchtowerCommandPolicy.validate(argv: argv)
        self.kind = kind
        self.argv = argv
        self.display = display ?? argv.joined(separator: " ")
        self.copiesToClipboard = copiesToClipboard
        self.requiresUserApproval = requiresUserApproval
    }
}

public enum VisibleTerminalActionKind: String, Codable, Equatable, Sendable {
    case tmuxAttachOrNewWindow = "tmux_attach_or_new_window"
    case openProjectResumePlan = "open_project_resume_plan"
    case copiedCommandFallback = "copied_command_fallback"
    case bestEffortFocusRequest = "best_effort_focus_request"
}

public struct VisibleTerminalOpenPlan: Codable, Equatable, Sendable {
    public let workingDirectory: String
    public let terminalSource: TerminalSource
    public let resumeCommand: WatchtowerCommand
    public let canRequestTerminalFocus: Bool

    public init(
        workingDirectory: String,
        terminalSource: TerminalSource,
        resumeCommand: WatchtowerCommand,
        canRequestTerminalFocus: Bool
    ) {
        self.workingDirectory = workingDirectory
        self.terminalSource = terminalSource
        self.resumeCommand = resumeCommand
        self.canRequestTerminalFocus = canRequestTerminalFocus
    }
}

public struct VisibleTerminalAction: Codable, Equatable, Sendable {
    public let kind: VisibleTerminalActionKind
    public let label: String
    public let reason: String
    public let commands: [WatchtowerCommand]
    public let openPlan: VisibleTerminalOpenPlan?
    public let guidance: String?

    public init(
        kind: VisibleTerminalActionKind,
        label: String,
        reason: String,
        commands: [WatchtowerCommand],
        openPlan: VisibleTerminalOpenPlan? = nil,
        guidance: String? = nil
    ) {
        self.kind = kind
        self.label = label
        self.reason = reason
        self.commands = commands
        self.openPlan = openPlan
        self.guidance = guidance
    }
}

public struct ParentTakeoverGate: Codable, Equatable, Sendable {
    public let requiresUserApproval: Bool
    public let originalProcessActiveWriteRisk: Bool

    public init(requiresUserApproval: Bool = true, originalProcessActiveWriteRisk: Bool) {
        self.requiresUserApproval = requiresUserApproval
        self.originalProcessActiveWriteRisk = originalProcessActiveWriteRisk
    }
}

public enum RecoveryClassification: String, Codable, Equatable, Sendable {
    case retrying
    case stale
    case blocked
    case unknown
}

public enum RecoveryRecommendedAction: String, Codable, Equatable, Sendable {
    case interruptOriginalThenResumeSameSession = "interrupt_original_then_resume_same_session"
    case copyResumeCommandOnly = "copy_resume_command_only"
    case needsHuman = "needs_human"
}

public struct RecoveryDiagnosticEvidence: Codable, Equatable, Sendable {
    public let source: String
    public let summary: String
    public let observedAt: Date

    public init(source: String, summary: String, observedAt: Date) {
        self.source = source
        self.summary = summary
        self.observedAt = observedAt
    }
}

public struct RecoveryOriginalProcess: Codable, Equatable, Sendable {
    public let pid: Int?
    public let state: String
    public let activeWriteRisk: Bool

    public init(pid: Int?, state: String, activeWriteRisk: Bool) {
        self.pid = pid
        self.state = state
        self.activeWriteRisk = activeWriteRisk
    }
}

public struct RecoveryDiagnostic: Codable, Equatable, Sendable {
    public let schemaVersion: String
    public let sessionId: SessionId
    public let role: SessionRole
    public let classification: RecoveryClassification
    public let confidence: Double
    public let evidence: [RecoveryDiagnosticEvidence]
    public let originalProcess: RecoveryOriginalProcess
    public let recommendedAction: RecoveryRecommendedAction
    public let requiresUserApproval: Bool
    public let operatorMessage: String

    public init(
        sessionId: SessionId,
        role: SessionRole,
        classification: RecoveryClassification,
        confidence: Double,
        evidence: [RecoveryDiagnosticEvidence],
        originalProcess: RecoveryOriginalProcess,
        recommendedAction: RecoveryRecommendedAction,
        requiresUserApproval: Bool,
        operatorMessage: String,
        schemaVersion: String = "watchtower.recovery.v1"
    ) {
        self.schemaVersion = schemaVersion
        self.sessionId = sessionId
        self.role = role
        self.classification = classification
        self.confidence = confidence
        self.evidence = evidence
        self.originalProcess = originalProcess
        self.recommendedAction = recommendedAction
        self.requiresUserApproval = requiresUserApproval
        self.operatorMessage = operatorMessage
    }

    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }
}

public enum WatchtowerCommandPolicy {
    public static let manualTerminalGuidance = "请手动打开 Terminal，粘贴并运行已复制的命令。Watchtower 不会通过未知终端执行命令。"

    public static func copyableResumeCommand(sessionId: SessionId) throws -> WatchtowerCommand {
        try validate(sessionId: sessionId)
        return try WatchtowerCommand(
            kind: .copyRecoveryCommand,
            argv: [WatchtowerCommandExecutable.opencode.rawValue, "-s", sessionId.rawValue],
            copiesToClipboard: true,
            requiresUserApproval: false
        )
    }

    public static func parentTakeoverCommand(
        sessionId: SessionId,
        gate: ParentTakeoverGate
    ) throws -> WatchtowerCommand {
        try validate(sessionId: sessionId)
        guard gate.requiresUserApproval else {
            throw WatchtowerCommandValidationError.parentTakeoverRequiresApproval
        }
        guard gate.originalProcessActiveWriteRisk == false else {
            throw WatchtowerCommandValidationError.parentTakeoverBlockedByActiveWriteRisk
        }

        return try WatchtowerCommand(
            kind: .parentTakeover,
            argv: [WatchtowerCommandExecutable.opencode.rawValue, "-s", sessionId.rawValue],
            requiresUserApproval: true
        )
    }

    public static func tmuxListPanesCommand() throws -> WatchtowerCommand {
        try WatchtowerCommand(
            kind: .tmuxList,
            argv: [WatchtowerCommandExecutable.tmux.rawValue, "list-panes", "-a"]
        )
    }

    public static func tmuxAttachCommand(sessionId: SessionId) throws -> WatchtowerCommand {
        try validate(sessionId: sessionId)
        return try WatchtowerCommand(
            kind: .tmuxAttach,
            argv: [WatchtowerCommandExecutable.tmux.rawValue, "attach-session", "-t", sessionId.rawValue]
        )
    }

    public static func tmuxNewWindowCommand(projectPath: String, sessionId: SessionId, namingRule: TmuxNamingRule = .reuseDiscoveredPane) throws -> WatchtowerCommand {
        try validate(projectPath: projectPath)
        try validate(sessionId: sessionId)
        return try WatchtowerCommand(
            kind: .tmuxNewWindow,
            argv: [
                WatchtowerCommandExecutable.tmux.rawValue,
                "new-window",
                "-c",
                projectPath,
                "-n",
                tmuxSessionName(sessionId: sessionId, projectPath: projectPath, namingRule: namingRule),
                WatchtowerCommandExecutable.opencode.rawValue,
                "-s",
                sessionId.rawValue
            ]
        )
    }

    public static func openApplicationCommand(applicationName: String) throws -> WatchtowerCommand {
        let allowedApplications = ["Terminal", "iTerm", "iTerm2", "WezTerm"]
        guard allowedApplications.contains(applicationName) else {
            throw WatchtowerCommandValidationError.unknownExecutable(applicationName)
        }

        return try WatchtowerCommand(
            kind: .openApplication,
            argv: [WatchtowerCommandExecutable.open.rawValue, "-a", applicationName]
        )
    }

    public static func terminalFocusRequest(terminalSource: TerminalSource) throws -> VisibleTerminalAction {
        let applicationName: String
        switch terminalSource {
        case .terminalApp:
            applicationName = "Terminal"
        case .iTerm2:
            applicationName = "iTerm2"
        case .wezTerm:
            applicationName = "WezTerm"
        case .tmux, .projectOnly, .unknown:
            throw WatchtowerCommandValidationError.unknownExecutable(terminalSource.rawValue)
        }

        return VisibleTerminalAction(
            kind: .bestEffortFocusRequest,
            label: "打开终端应用",
            reason: "可通过 allowlisted open 应用请求打开终端；不会执行 AppleScript 或注入按键。",
            commands: [try openApplicationCommand(applicationName: applicationName)]
        )
    }

    public static func readOnlyDiagnosticInvocation(sessionId: SessionId) throws -> WatchtowerCommand {
        try validate(sessionId: sessionId)
        return try WatchtowerCommand(
            kind: .readOnlyDiagnostic,
            argv: [WatchtowerCommandExecutable.opencode.rawValue, "session", "info", sessionId.rawValue]
        )
    }

    public static func visibleTerminalAction(
        projectPath: String,
        sessionId: SessionId,
        terminalSource: TerminalSource,
        tmuxNamingRule: TmuxNamingRule = .reuseDiscoveredPane,
        unknownTerminalBehavior: UnknownTerminalBehavior = .copyCommand
    ) throws -> VisibleTerminalAction {
        switch terminalSource {
        case .tmux:
            return VisibleTerminalAction(
                kind: .tmuxAttachOrNewWindow,
                label: "复制 tmux 命令",
                reason: "tmux 来源可控但当前 UI 不直接执行 tmux；复制 attach 或新窗口命令后由用户手动运行。",
                commands: [
                    try tmuxAttachCommand(sessionId: sessionId),
                    try tmuxNewWindowCommand(projectPath: projectPath, sessionId: sessionId, namingRule: tmuxNamingRule)
                ]
            )
        case .terminalApp, .iTerm2, .wezTerm:
            return try terminalFocusRequest(terminalSource: terminalSource)
        case .projectOnly:
            let resumeCommand = try copyableResumeCommand(sessionId: sessionId)
            return VisibleTerminalAction(
                kind: .openProjectResumePlan,
                label: unknownTerminalBehavior == .showDetailsOnly ? "只显示详情" : "打开项目终端",
                reason: unknownTerminalBehavior == .showDetailsOnly
                    ? "设置要求无法定位终端时只显示详情；这里保留可复制恢复命令，不自动打开终端。"
                    : "已知项目路径但没有可控终端；生成打开可见终端并恢复会话的数据计划，核心层不会执行。",
                commands: unknownTerminalBehavior == .showDetailsOnly ? [] : [resumeCommand],
                openPlan: VisibleTerminalOpenPlan(
                    workingDirectory: projectPath,
                    terminalSource: .projectOnly,
                    resumeCommand: resumeCommand,
                    canRequestTerminalFocus: unknownTerminalBehavior == .openNewTerminal
                ),
                guidance: unknownTerminalBehavior == .showDetailsOnly ? "已按设置只显示详情；如需恢复，请手动复制恢复命令。" : manualTerminalGuidance
            )
        case .unknown:
            if unknownTerminalBehavior == .showDetailsOnly {
                return VisibleTerminalAction(
                    kind: .copiedCommandFallback,
                    label: "只显示详情",
                    reason: "设置要求无法定位终端时只显示详情；Watchtower 不生成自动打开动作。",
                    commands: [],
                    guidance: "已按设置只显示详情；如需恢复，请手动复制恢复命令。"
                )
            }
            return VisibleTerminalAction(
                kind: .copiedCommandFallback,
                label: unknownTerminalBehavior == .openNewTerminal ? "打开新终端" : "复制可执行命令",
                reason: unknownTerminalBehavior == .openNewTerminal
                    ? "无法定位原终端；设置允许打开新终端，因此提供可复制恢复命令和手动打开指引。"
                    : "终端来源不可控，只提供可复制恢复命令并要求用户手动打开终端运行。",
                commands: [try copyableResumeCommand(sessionId: sessionId)],
                guidance: manualTerminalGuidance
            )
        }
    }

    public static func recoveryDiagnostic(
        sessionId: SessionId,
        role: SessionRole,
        classification: RecoveryClassification,
        confidence: Double,
        evidence: [RecoveryDiagnosticEvidence],
        originalProcess: RecoveryOriginalProcess,
        recommendedAction: RecoveryRecommendedAction,
        operatorMessage: String
    ) -> RecoveryDiagnostic {
        RecoveryDiagnostic(
            sessionId: sessionId,
            role: role,
            classification: classification,
            confidence: confidence,
            evidence: evidence,
            originalProcess: originalProcess,
            recommendedAction: recommendedAction,
            requiresUserApproval: role == .parent,
            operatorMessage: operatorMessage
        )
    }

    public static func validate(argv: [String]) throws {
        guard let executable = argv.first, executable.isEmpty == false else {
            throw WatchtowerCommandValidationError.emptyExecutable
        }
        guard executable != "/bin/sh" && executable != "sh" && executable != "bash" else {
            throw WatchtowerCommandValidationError.shellExecutableRejected(executable)
        }
        guard WatchtowerCommandExecutable(rawValue: executable) != nil else {
            throw WatchtowerCommandValidationError.unknownExecutable(executable)
        }

        let rejectedExactArguments = ["/bin/sh", "kill", "killall", "git " + "push", "git " + "reset"]
        for argument in argv {
            if containsShellMetacharacter(argument) {
                throw WatchtowerCommandValidationError.unsafeArgument(argument)
            }
            if rejectedExactArguments.contains(argument) {
                throw WatchtowerCommandValidationError.unsafeArgument(argument)
            }
        }
    }

    private static func validate(sessionId: SessionId) throws {
        let pattern = #"^ses_[A-Za-z0-9_]+$"#
        guard sessionId.rawValue.range(of: pattern, options: .regularExpression) != nil else {
            throw WatchtowerCommandValidationError.invalidSessionId(sessionId.rawValue)
        }
    }

    private static func validate(projectPath: String) throws {
        guard projectPath.hasPrefix("/"), projectPath.contains("..") == false else {
            throw WatchtowerCommandValidationError.invalidProjectPath(projectPath)
        }
        if containsShellMetacharacter(projectPath) {
            throw WatchtowerCommandValidationError.invalidProjectPath(projectPath)
        }
    }

    private static func containsShellMetacharacter(_ value: String) -> Bool {
        value.range(of: #"[;&|`\n\r<>$]"#, options: .regularExpression) != nil
    }

    private static func tmuxSessionName(sessionId: SessionId, projectPath: String, namingRule: TmuxNamingRule) -> String {
        switch namingRule {
        case .reuseDiscoveredPane, .shortSessionId:
            return String(sessionId.rawValue.prefix(18))
        case .projectAndSession:
            let projectName = URL(fileURLWithPath: projectPath).lastPathComponent
                .filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
            let safeProjectName = projectName.isEmpty ? "project" : String(projectName.prefix(24))
            return "\(safeProjectName)-\(sessionId.rawValue.prefix(12))"
        }
    }
}

public struct TmuxPaneSnapshot: Codable, Equatable, Sendable {
    public let sessionName: String
    public let windowIndex: Int
    public let paneIndex: Int
    public let paneId: String
    public let pid: Int?
    public let currentPath: String?
    public let status: String?
    public let commandLine: String
    public let sessionId: SessionId?

    public init(
        sessionName: String,
        windowIndex: Int,
        paneIndex: Int,
        paneId: String,
        pid: Int?,
        currentPath: String?,
        status: String?,
        commandLine: String,
        sessionId: SessionId?
    ) {
        self.sessionName = sessionName
        self.windowIndex = windowIndex
        self.paneIndex = paneIndex
        self.paneId = paneId
        self.pid = pid
        self.currentPath = currentPath
        self.status = status
        self.commandLine = commandLine
        self.sessionId = sessionId
    }

    public var targetDisplay: String {
        "\(sessionName):\(windowIndex).\(paneIndex)"
    }
}

public struct TerminalProcessSnapshot: Codable, Equatable, Sendable {
    public let pid: Int?
    public let ppid: Int?
    public let state: String
    public let commandLine: String
    public let sessionId: SessionId?
    public let activeWriteRisk: Bool

    public init(
        pid: Int?,
        ppid: Int?,
        state: String,
        commandLine: String,
        sessionId: SessionId?,
        activeWriteRisk: Bool
    ) {
        self.pid = pid
        self.ppid = ppid
        self.state = state
        self.commandLine = commandLine
        self.sessionId = sessionId
        self.activeWriteRisk = activeWriteRisk
    }
}

public struct TerminalVisibilityHint: Codable, Equatable, Sendable {
    public let source: TerminalSource
    public let projectPath: String?
    public let sessionId: SessionId?
    public let explanationZhCN: String?

    public init(
        source: TerminalSource,
        projectPath: String?,
        sessionId: SessionId?,
        explanationZhCN: String?
    ) {
        self.source = source
        self.projectPath = projectPath
        self.sessionId = sessionId
        self.explanationZhCN = explanationZhCN
    }
}

public struct TerminalSessionAttachment: Codable, Equatable, Sendable {
    public let sessionId: SessionId
    public let terminalSource: TerminalSource
    public let projectPath: String?
    public let tmuxPane: TmuxPaneSnapshot?
    public let process: TerminalProcessSnapshot
    public let visibleTerminalAction: VisibleTerminalAction

    public init(
        sessionId: SessionId,
        terminalSource: TerminalSource,
        projectPath: String?,
        tmuxPane: TmuxPaneSnapshot?,
        process: TerminalProcessSnapshot,
        visibleTerminalAction: VisibleTerminalAction
    ) {
        self.sessionId = sessionId
        self.terminalSource = terminalSource
        self.projectPath = projectPath
        self.tmuxPane = tmuxPane
        self.process = process
        self.visibleTerminalAction = visibleTerminalAction
    }
}

public struct TerminalSourceAdapterResult: Codable, Equatable, Sendable {
    public let tmuxPanes: [TmuxPaneSnapshot]
    public let processes: [TerminalProcessSnapshot]
    public let terminalHints: [TerminalVisibilityHint]
    public let attachments: [TerminalSessionAttachment]

    public init(
        tmuxPanes: [TmuxPaneSnapshot],
        processes: [TerminalProcessSnapshot],
        terminalHints: [TerminalVisibilityHint],
        attachments: [TerminalSessionAttachment]
    ) {
        self.tmuxPanes = tmuxPanes
        self.processes = processes
        self.terminalHints = terminalHints
        self.attachments = attachments
    }

    public func attachment(for sessionId: SessionId) -> TerminalSessionAttachment? {
        attachments.first { $0.sessionId == sessionId }
    }
}

public final class TerminalSourceAdapter: @unchecked Sendable {
    public init() {}

    public func parse(
        tmuxListPanesOutput: String,
        processListOutput: String,
        terminalHintJSONs: [Data] = [],
        specifiedProjectPath: String? = nil,
        specifiedSessionId: SessionId? = nil
    ) throws -> TerminalSourceAdapterResult {
        let tmuxPanes = Self.parseTmuxPanes(tmuxListPanesOutput)
        let processes = Self.parseProcesses(processListOutput)
        let terminalHints = Self.parseTerminalHints(terminalHintJSONs)
        let attachments = try makeAttachments(
            tmuxPanes: tmuxPanes,
            processes: processes,
            terminalHints: terminalHints,
            specifiedProjectPath: specifiedProjectPath,
            specifiedSessionId: specifiedSessionId
        )

        return TerminalSourceAdapterResult(
            tmuxPanes: tmuxPanes,
            processes: processes,
            terminalHints: terminalHints,
            attachments: attachments
        )
    }

    private func makeAttachments(
        tmuxPanes: [TmuxPaneSnapshot],
        processes: [TerminalProcessSnapshot],
        terminalHints: [TerminalVisibilityHint],
        specifiedProjectPath: String?,
        specifiedSessionId: SessionId?
    ) throws -> [TerminalSessionAttachment] {
        var sessionIds = Set<TerminalSessionKey>()
        for sessionId in tmuxPanes.compactMap(\.sessionId) {
            sessionIds.insert(TerminalSessionKey(sessionId))
        }
        for sessionId in processes.compactMap(\.sessionId) {
            sessionIds.insert(TerminalSessionKey(sessionId))
        }
        for sessionId in terminalHints.compactMap(\.sessionId) {
            sessionIds.insert(TerminalSessionKey(sessionId))
        }
        if let specifiedSessionId {
            sessionIds.insert(TerminalSessionKey(specifiedSessionId))
        }

        return try sessionIds
            .map(\.sessionId)
            .sorted { $0.rawValue < $1.rawValue }
            .map { sessionId in
                let tmuxPane = tmuxPanes.first { $0.sessionId == sessionId }
                let matchingProcess = processes.first { $0.sessionId == sessionId }
                let hint = terminalHints.first { $0.sessionId == sessionId }
                let projectPath = tmuxPane?.currentPath ?? hint?.projectPath ?? specifiedProjectPath
                let source = tmuxPane == nil ? (hint?.source ?? .unknown) : TerminalSource.tmux
                let process = matchingProcess ?? TerminalProcessSnapshot(
                    pid: nil,
                    ppid: nil,
                    state: "exited",
                    commandLine: "",
                    sessionId: sessionId,
                    activeWriteRisk: false
                )

                return TerminalSessionAttachment(
                    sessionId: sessionId,
                    terminalSource: source,
                    projectPath: projectPath,
                    tmuxPane: tmuxPane,
                    process: process,
                    visibleTerminalAction: try visibleTerminalAction(
                        sessionId: sessionId,
                        terminalSource: source,
                        projectPath: projectPath,
                        tmuxPane: tmuxPane
                    )
                )
            }
    }

    private func visibleTerminalAction(
        sessionId: SessionId,
        terminalSource: TerminalSource,
        projectPath: String?,
        tmuxPane: TmuxPaneSnapshot?
    ) throws -> VisibleTerminalAction {
        if terminalSource == .tmux, let tmuxPane {
            return VisibleTerminalAction(
                kind: .tmuxAttachOrNewWindow,
                label: "复制 tmux 命令",
                reason: "tmux 来源可控，生成 attach/select 数据指向已知窗口和 pane；当前 UI 复制命令并要求用户手动运行。",
                commands: [
                    try WatchtowerCommand(
                        kind: .tmuxAttach,
                        argv: [WatchtowerCommandExecutable.tmux.rawValue, "attach-session", "-t", tmuxPane.sessionName],
                        display: "tmux attach-session -t \(tmuxPane.sessionName) (select \(tmuxPane.targetDisplay))"
                    )
                ]
            )
        }

        if terminalSource == .tmux, let projectPath {
            return try WatchtowerCommandPolicy.visibleTerminalAction(
                projectPath: projectPath,
                sessionId: sessionId,
                terminalSource: .tmux
            )
        }

        if terminalSource == .projectOnly, let projectPath {
            let resumeCommand = try WatchtowerCommandPolicy.copyableResumeCommand(sessionId: sessionId)
            return VisibleTerminalAction(
                kind: .openProjectResumePlan,
                label: "打开项目终端",
                reason: "已知项目路径但没有 tmux 目标；生成打开可见终端并在项目目录恢复会话的数据计划，核心层不会执行。",
                commands: [resumeCommand],
                openPlan: VisibleTerminalOpenPlan(
                    workingDirectory: projectPath,
                    terminalSource: .projectOnly,
                    resumeCommand: resumeCommand,
                    canRequestTerminalFocus: false
                ),
                guidance: WatchtowerCommandPolicy.manualTerminalGuidance
            )
        }

        if terminalSource == .terminalApp || terminalSource == .iTerm2 || terminalSource == .wezTerm {
            return try WatchtowerCommandPolicy.terminalFocusRequest(terminalSource: terminalSource)
        }

        return VisibleTerminalAction(
            kind: .copiedCommandFallback,
            label: "复制恢复命令",
            reason: "无法定位或控制终端来源，只能复制恢复命令并提示用户手动打开。",
            commands: [try WatchtowerCommandPolicy.copyableResumeCommand(sessionId: sessionId)],
            guidance: WatchtowerCommandPolicy.manualTerminalGuidance
        )
    }

    private static func parseTmuxPanes(_ output: String) -> [TmuxPaneSnapshot] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { rawLine in
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            guard line.isEmpty == false, line.hasPrefix("#") == false else { return nil }

            let parts = line.split(separator: " ", maxSplits: 6, omittingEmptySubsequences: true).map(String.init)
            guard parts.count >= 7,
                  let target = parseTmuxTarget(parts[0]) else {
                return nil
            }

            return TmuxPaneSnapshot(
                sessionName: target.sessionName,
                windowIndex: target.windowIndex,
                paneIndex: target.paneIndex,
                paneId: parts[1],
                pid: Int(parts[2]),
                currentPath: parts[3],
                status: parts[4],
                commandLine: parts[6],
                sessionId: parseSessionId(from: parts[6])
            )
        }
    }

    private static func parseTmuxTarget(_ value: String) -> (sessionName: String, windowIndex: Int, paneIndex: Int)? {
        guard let match = value.firstMatch(of: #"^([^:]+):(\d+)\.(\d+)$"#),
              let windowIndex = Int(match[2]),
              let paneIndex = Int(match[3]) else {
            return nil
        }

        return (match[1], windowIndex, paneIndex)
    }

    private static func parseProcesses(_ output: String) -> [TerminalProcessSnapshot] {
        output.split(separator: "\n", omittingEmptySubsequences: true).compactMap { rawLine in
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            guard line.isEmpty == false,
                  line.hasPrefix("#") == false,
                  line.hasPrefix("PID") == false else {
                return nil
            }

            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true).map(String.init)
            guard parts.count == 4 else { return nil }
            let state = parts[2]

            return TerminalProcessSnapshot(
                pid: Int(parts[0]),
                ppid: Int(parts[1]),
                state: state,
                commandLine: parts[3],
                sessionId: parseSessionId(from: parts[3]),
                activeWriteRisk: activeWriteRisk(forProcessState: state, commandLine: parts[3])
            )
        }
    }

    private static func activeWriteRisk(forProcessState state: String, commandLine: String) -> Bool {
        guard commandLine.contains("opencode -s") else { return false }
        let lowered = state.lowercased()
        return lowered.contains("z") == false
            && lowered.contains("x") == false
            && lowered.contains("exited") == false
            && lowered.contains("done") == false
    }

    private static func parseTerminalHints(_ inputs: [Data]) -> [TerminalVisibilityHint] {
        let decoder = JSONDecoder()
        return inputs.compactMap { data in
            guard let raw = try? decoder.decode(RawTerminalVisibilityHint.self, from: data) else {
                return nil
            }
            return raw.hint
        }
    }

    private static func parseSessionId(from value: String) -> SessionId? {
        guard let match = value.firstMatch(of: #"\b(ses_[A-Za-z0-9_]+)\b"#) else {
            return nil
        }
        return SessionId(rawValue: match[1])
    }
}

private struct TerminalSessionKey: Hashable {
    let sessionId: SessionId

    init(_ sessionId: SessionId) {
        self.sessionId = sessionId
    }
}

private struct RawTerminalVisibilityHint: Decodable {
    let source: String?
    let terminalVisibility: String?
    let projectPath: String?
    let sessionId: String?
    let explanationZhCN: String?

    var hint: TerminalVisibilityHint {
        TerminalVisibilityHint(
            source: terminalSource,
            projectPath: projectPath,
            sessionId: sessionId.map { SessionId(rawValue: $0) },
            explanationZhCN: explanationZhCN
        )
    }

    private var terminalSource: TerminalSource {
        switch terminalVisibility?.lowercased() {
        case "project-only", "projectonly":
            return .projectOnly
        case "unknown":
            return .unknown
        default:
            switch source?.lowercased() {
            case "tmux":
                return .tmux
            case "terminal", "terminalapp", "terminal.app":
                return .terminalApp
            case "iterm", "iterm2":
                return .iTerm2
            case "wezterm":
                return .wezTerm
            case "project-only", "projectonly":
                return .projectOnly
            default:
                return .unknown
            }
        }
    }
}

public enum AuditEventType: String, Codable, CaseIterable, Equatable, Sendable {
    case appLaunched = "app_launched"
    case settingsChanged = "settings_changed"
    case sessionDiscovered = "session_discovered"
    case statusChanged = "status_changed"
    case staleDetected = "stale_detected"
    case diagnosticStarted = "diagnostic_started"
    case diagnosticCompleted = "diagnostic_completed"
    case recoveryCommandCopied = "recovery_command_copied"
    case terminalFocusAttempted = "terminal_focus_attempted"
    case gentleInterruptRequested = "gentle_interrupt_requested"
    case takeoverRequested = "takeover_requested"
    case takeoverBlocked = "takeover_blocked"
    case childRelaunchRequested = "child_relaunch_requested"
    case permissionChanged = "permission_changed"
    case degradedSourceRead = "degraded_source_read"
}

public struct AuditEvent: Codable, Equatable, Sendable {
    public let id: String
    public let type: AuditEventType
    public let timestamp: Date
    public let summary: String?
    public let metadata: [String: String]

    public init(
        id: String = UUID().uuidString,
        type: AuditEventType,
        timestamp: Date = Date(),
        summary: String? = nil,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
        self.summary = summary
        self.metadata = metadata
    }
}

public enum AuditRedactor: Sendable {
    public static func redact(_ value: String) -> String {
        var redacted = value
        let patterns = [
            "(?s)-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----",
            "(?im)^\\s*(?:export\\s+)?[A-Z0-9_]*(?:API[_-]?KEY|TOKEN|SECRET|PASSWORD|COOKIE)[A-Z0-9_]*\\s*=\\s*.*$",
            "(?i)\\b(?:password|cookie)\\s*=\\s*[^\\s\"'&;]+",
            "(?i)\\b(?:bearer|token)\\s+[A-Za-z0-9._~+/=-]+",
            "\\b(?:sk|pk)-[A-Za-z0-9_-]+\\b"
        ]

        for pattern in patterns {
            redacted = redacted.replacingOccurrences(
                of: pattern,
                with: "[REDACTED]",
                options: .regularExpression
            )
        }

        return redacted
    }

    public static func redact(metadata: [String: String]) -> [String: String] {
        metadata.reduce(into: [:]) { result, entry in
            if keyRequiresFullRedaction(entry.key) {
                result[entry.key] = "[REDACTED]"
            } else {
                result[entry.key] = redact(entry.value)
            }
        }
    }

    private static func keyRequiresFullRedaction(_ key: String) -> Bool {
        let normalized = key.lowercased()
        return normalized.contains("prompt")
            || normalized.contains("toolarg")
            || normalized == "args"
            || normalized == "arguments"
            || normalized.hasSuffix("arguments")
    }
}

public final class WatchtowerAuditLog: @unchecked Sendable {
    public let fileManager: FileManager
    public let storageRoot: URL

    public var auditDirectoryURL: URL {
        storageRoot.appendingPathComponent("audit", isDirectory: true)
    }

    public var auditFileURL: URL {
        auditDirectoryURL.appendingPathComponent("watchtower-audit.jsonl", isDirectory: false)
    }

    public init(fileManager: FileManager = .default, storageRoot: URL? = nil) {
        self.fileManager = fileManager
        self.storageRoot = storageRoot ?? WatchtowerSettingsStore.defaultStorageRoot(fileManager: fileManager)
    }

    public func append(
        type: AuditEventType,
        summary: String? = nil,
        metadata: [String: String] = [:],
        settings: WatchtowerSettings = .default,
        timestamp: Date = Date()
    ) throws {
        if settings.historyCleanupEnabled {
            try pruneRetention(retentionDays: settings.auditRetentionDays, now: timestamp)
        }

        let event = AuditEvent(
            type: type,
            timestamp: timestamp,
            summary: summary.map(AuditRedactor.redact),
            metadata: AuditRedactor.redact(metadata: metadata)
        )
        let line = try Self.makeEncoder().encode(event) + Data("\n".utf8)

        try fileManager.createDirectory(at: auditDirectoryURL, withIntermediateDirectories: true)
        if fileManager.fileExists(atPath: auditFileURL.path) {
            let handle = try FileHandle(forWritingTo: auditFileURL)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } else {
            try line.write(to: auditFileURL, options: [.atomic])
        }
    }

    public func pruneRetention(retentionDays: Int, now: Date = Date()) throws {
        guard retentionDays >= 0, fileManager.fileExists(atPath: auditFileURL.path) else {
            return
        }

        let cutoff = now.addingTimeInterval(-Double(retentionDays) * 24 * 60 * 60)
        let data = try Data(contentsOf: auditFileURL)
        guard let contents = String(data: data, encoding: .utf8), contents.isEmpty == false else {
            return
        }

        let decoder = Self.makeDecoder()
        var retainedLines: [String] = []
        for line in contents.split(separator: "\n", omittingEmptySubsequences: true) {
            let lineString = String(line)
            guard let lineData = lineString.data(using: .utf8),
                  let event = try? decoder.decode(AuditEvent.self, from: lineData) else {
                continue
            }

            if event.timestamp >= cutoff {
                retainedLines.append(lineString)
            }
        }

        let retainedContents = retainedLines.isEmpty ? "" : retainedLines.joined(separator: "\n") + "\n"
        try fileManager.createDirectory(at: auditDirectoryURL, withIntermediateDirectories: true)
        try Data(retainedContents.utf8).write(to: auditFileURL, options: [.atomic])
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
