import XCTest
import SQLite3
@testable import WatchtowerCore

final class WatchtowerCoreTests: XCTestCase {
    func testBuildInfoMatchesNativeMacOSScaffold() {
        let info = WatchtowerBuildInfo.current

        XCTAssertEqual(info.appName, "Watchtower")
        XCTAssertEqual(info.bundleIdentifier, "local.watchtower.app")
        XCTAssertEqual(info.minimumMacOSVersion, "14.0")
        XCTAssertEqual(info.supportedArchitecture, "arm64")
    }
}

final class DiscoveryFixtureCoverageTests: XCTestCase {
    private var fixturesURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures", isDirectory: true)
    }

    func testDiscoveryFixturesIncludeRequiredFilesAndRoots() throws {
        let requiredFiles = [
            "opencode-active-session.json",
            "opencode-stale-session.json",
            "opencode-missing-title.json",
            "sisyphus-boulder-active.json",
            "sisyphus-plan-current-task.md",
            "tmux-list-panes.txt",
            "process-list.txt",
            "project-only-terminal.json",
            "unknown-terminal-session.json",
            "corrupt-json.json",
            "secret-bearing-diagnostic.txt"
        ]

        for fileName in requiredFiles {
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: fixturesURL.appendingPathComponent(fileName).path),
                "Missing discovery fixture: \(fileName)"
            )
        }

        for directoryName in ["ui-happy", "ui-unknown-terminal", "ui-degraded"] {
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(
                atPath: fixturesURL.appendingPathComponent(directoryName, isDirectory: true).path,
                isDirectory: &isDirectory
            )
            XCTAssertTrue(exists && isDirectory.boolValue, "Missing discovery fixture root: \(directoryName)")
        }
    }

    func testDiscoveryFixturesRepresentRequiredSourceTypes() throws {
        let sourceFixtures = [
            "opencode": [
                "opencode-active-session.json",
                "opencode-stale-session.json",
                "opencode-missing-title.json"
            ],
            "sisyphus": [
                "sisyphus-boulder-active.json",
                "sisyphus-plan-current-task.md"
            ],
            "tmux": [
                "tmux-list-panes.txt"
            ],
            "process": [
                "process-list.txt"
            ]
        ]

        for (sourceType, fileNames) in sourceFixtures {
            let combinedContent = try fileNames
                .map { try fixtureText(named: $0) }
                .joined(separator: "\n")

            XCTAssertTrue(
                combinedContent.localizedCaseInsensitiveContains(sourceType),
                "Expected \(fileNames) to represent source type \(sourceType)"
            )
            XCTAssertTrue(combinedContent.contains("/Users/fixture/watchtower"))
        }
    }

    func testDiscoveryFixturesCoverFallbackCorruptDataAndFakeSecrets() throws {
        let projectOnlyTerminal = try fixtureText(named: "project-only-terminal.json")
        XCTAssertTrue(projectOnlyTerminal.contains("project-only"))
        XCTAssertTrue(projectOnlyTerminal.contains("ses_fixture_parent_123"))

        let unknownTerminal = try fixtureText(named: "unknown-terminal-session.json")
        XCTAssertTrue(unknownTerminal.contains("unknown"))
        XCTAssertTrue(unknownTerminal.contains("opencode -s ses_fixture_child_456"))

        let corruptData = try Data(contentsOf: fixturesURL.appendingPathComponent("corrupt-json.json"))
        XCTAssertThrowsError(try JSONSerialization.jsonObject(with: corruptData))

        let diagnostic = try fixtureText(named: "secret-bearing-diagnostic.txt")
        XCTAssertTrue(diagnostic.contains("sk-test-secret"))
        XCTAssertTrue(diagnostic.contains("OPENAI_API_KEY=fake"))
        XCTAssertTrue(diagnostic.contains("password=fake"))
        XCTAssertTrue(diagnostic.contains("cookie=fake"))
        XCTAssertFalse(diagnostic.contains("sk-live"))
        XCTAssertFalse(diagnostic.contains("REAL_"))
        XCTAssertFalse(diagnostic.contains("PRIVATE KEY"))
    }

    private func fixtureText(named fileName: String) throws -> String {
        try String(contentsOf: fixturesURL.appendingPathComponent(fileName), encoding: .utf8)
    }
}

final class OpenCodeSessionAdapterTests: XCTestCase {
    private var fixturesURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures", isDirectory: true)
    }

    func testOpenCodeActiveFixtureParsesSessionMetadata() throws {
        let result = readFixture(named: "opencode-active-session.json")

        XCTAssertEqual(result.status, .parsed)
        XCTAssertNil(result.errorSummary)
        XCTAssertEqual(result.rawSourceConfidence, 0.95)

        let session = try XCTUnwrap(result.session)
        XCTAssertEqual(session.id, SessionId(rawValue: "ses_fixture_parent_123"))
        XCTAssertEqual(session.title, "实现 Watchtower MVP")
        XCTAssertEqual(session.projectPath, "/Users/fixture/watchtower")
        XCTAssertEqual(session.projectName, "watchtower")
        XCTAssertNotNil(session.lastActivityAt)
        XCTAssertEqual(session.roleHint, .parent)
        XCTAssertEqual(session.statusHint, .active)
        XCTAssertEqual(session.terminalInfo?.source, .tmux)
        XCTAssertEqual(session.terminalInfo?.sessionName, "watchtower-main")
        XCTAssertEqual(session.terminalInfo?.windowIndex, 1)
        XCTAssertEqual(session.terminalInfo?.paneIndex, 0)

        let watchtowerSession = session.watchtowerSession
        XCTAssertEqual(watchtowerSession.displayName, "实现 Watchtower MVP")
        XCTAssertEqual(watchtowerSession.terminalSource, .tmux)
    }

    func testOpenCodeMissingTitleFixtureReturnsNilTitleWithoutCrash() throws {
        let result = readFixture(named: "opencode-missing-title.json")

        XCTAssertEqual(result.status, .parsed)
        XCTAssertNil(result.errorSummary)

        let session = try XCTUnwrap(result.session)
        XCTAssertEqual(session.id, SessionId(rawValue: "ses_fixture_parent_123"))
        XCTAssertNil(session.title)
        XCTAssertEqual(session.projectName, "watchtower")
        XCTAssertEqual(session.roleHint, .parent)
        XCTAssertEqual(session.statusHint, .idle)
        XCTAssertEqual(session.watchtowerSession.displayName, "watchtower")
    }

    func testOpenCodeCorruptFixtureReturnsDegradedSource() throws {
        let result = readFixture(named: "corrupt-json.json")

        XCTAssertEqual(result.status, .degraded)
        XCTAssertNil(result.session)
        XCTAssertEqual(result.rawSourceConfidence, 0)

        let summary = try XCTUnwrap(result.errorSummary)
        XCTAssertTrue(summary.contains("opencode_metadata_unreadable_or_invalid"))
        XCTAssertTrue(summary.contains("source=opencode"))
        XCTAssertTrue(summary.contains("file=corrupt-json.json"))
        XCTAssertFalse(summary.contains("/Users/fixture/watchtower"))
        XCTAssertFalse(summary.contains("ses_fixture_parent_123"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("prompt"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("tool"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("secret"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("token"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("password"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("cookie"))
    }

    func testOpenCodeDiscoveryResultReadsCandidatePaths() throws {
        let activeCandidate = candidate(named: "opencode-active-session.json")
        let missingTitleCandidate = candidate(named: "opencode-missing-title.json")
        let discovery = OpenCodeSessionDiscoveryResult(candidates: [activeCandidate, missingTitleCandidate])

        let results = OpenCodeSessionAdapter().read(discovery)

        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results.map(\.status), [.parsed, .parsed])
        XCTAssertEqual(results.compactMap { $0.session?.projectName }, ["watchtower", "watchtower"])
    }

    func testOpenCodeSQLiteDatabaseReadsRecentSessionsReadOnly() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("watchtower-opencode-db-test", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let dbURL = root.appendingPathComponent("opencode.db", isDirectory: false)
        try makeOpenCodeDatabase(at: dbURL)

        let discovery = OpenCodeSessionDiscoveryResult(candidates: [
            OpenCodeSessionSourceCandidate(metadataURL: dbURL, sourceDescription: "default_opencode_sqlite_database")
        ])
        let results = OpenCodeSessionAdapter().read(discovery)

        XCTAssertEqual(results.map(\.status), [.parsed, .parsed])
        XCTAssertEqual(results.compactMap { $0.session?.id.rawValue }, ["ses_child_456", "ses_parent_123"])
        XCTAssertEqual(results.first?.session?.roleHint, .child)
        XCTAssertEqual(results.last?.session?.roleHint, .parent)
        XCTAssertEqual(results.first?.session?.projectPath, "/Users/fixture/watchtower")
        XCTAssertEqual(results.first?.session?.projectName, "watchtower")
        XCTAssertNotNil(results.first?.session?.lastActivityAt)
    }

    func testDefaultLocalDiscoveryUsesHomeOpenCodeDatabaseAndKeepsInjectedOverride() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("watchtower-opencode-discovery-test", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let home = root.appendingPathComponent("home", isDirectory: true)
        let dataRoot = home
            .appendingPathComponent(".local", isDirectory: true)
            .appendingPathComponent("share", isDirectory: true)
            .appendingPathComponent("opencode", isDirectory: true)
        try FileManager.default.createDirectory(at: dataRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let dbURL = dataRoot.appendingPathComponent("opencode.db", isDirectory: false)
        try Data().write(to: dbURL)
        let injectedURL = root.appendingPathComponent("injected.json", isDirectory: false)
        try Data("{}".utf8).write(to: injectedURL)

        let discovery = OpenCodeLocalDiscovery(homeDirectory: home).discover(
            injectedMetadataPaths: [injectedURL.path],
            automaticDiscoveryEnabled: true
        )

        XCTAssertEqual(discovery.candidates.map(\.metadataURL.path), [injectedURL.path, dbURL.path])
        XCTAssertEqual(discovery.candidates.map(\.sourceDescription), ["injected_opencode_metadata", "default_opencode_sqlite_database"])

        let disabledDiscovery = OpenCodeLocalDiscovery(homeDirectory: home).discover(
            injectedMetadataPaths: [injectedURL.path],
            automaticDiscoveryEnabled: false
        )
        XCTAssertEqual(disabledDiscovery.candidates.map(\.metadataURL.path), [injectedURL.path])
    }

    private func readFixture(named fileName: String) -> OpenCodeSessionSourceResult {
        OpenCodeSessionAdapter().read(candidate(named: fileName))
    }

    private func candidate(named fileName: String) -> OpenCodeSessionSourceCandidate {
        OpenCodeSessionSourceCandidate(
            metadataURL: fixturesURL.appendingPathComponent(fileName, isDirectory: false),
            sourceDescription: "fixture"
        )
    }

    private func makeOpenCodeDatabase(at url: URL) throws {
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open_v2(url.path, &db, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE, nil), SQLITE_OK)
        guard let db else { return }
        defer { sqlite3_close(db) }
        try execute("""
        CREATE TABLE session (
            id TEXT PRIMARY KEY,
            project_id TEXT NOT NULL,
            parent_id TEXT,
            slug TEXT NOT NULL,
            directory TEXT NOT NULL,
            title TEXT NOT NULL,
            version TEXT NOT NULL,
            time_created INTEGER NOT NULL,
            time_updated INTEGER NOT NULL,
            time_archived INTEGER
        );
        """, db: db)
        try execute("""
        INSERT INTO session (id, project_id, parent_id, slug, directory, title, version, time_created, time_updated, time_archived)
        VALUES
            ('ses_parent_123', 'project_watchtower', NULL, 'parent', '/Users/fixture/watchtower', '主会话', 'test', 1800000000000, 1800000000000, NULL),
            ('ses_child_456', 'project_watchtower', 'ses_parent_123', 'child', '/Users/fixture/watchtower', '子会话', 'test', 1800000001000, 1800000001000, NULL),
            ('ses_archived_789', 'project_watchtower', NULL, 'archived', '/Users/fixture/watchtower', '归档会话', 'test', 1800000002000, 1800000002000, 1800000003000);
        """, db: db)
    }

    private func execute(_ sql: String, db: OpaquePointer) throws {
        var error: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(db, sql, nil, nil, &error)
        if let error {
            defer { sqlite3_free(error) }
            XCTFail(String(cString: error))
        }
        XCTAssertEqual(result, SQLITE_OK)
    }
}

final class SisyphusAdapterTests: XCTestCase {
    private var fixturesURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures", isDirectory: true)
    }

    private var temporaryRootURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        temporaryRootURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("watchtower-sisyphus-adapter-tests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: temporaryRootURL, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let temporaryRootURL, FileManager.default.fileExists(atPath: temporaryRootURL.path) {
            try FileManager.default.removeItem(at: temporaryRootURL)
        }
        try super.tearDownWithError()
    }

    func testSisyphusBoulderFixtureExtractsPlanName() throws {
        let projectRootURL = try makeProjectRoot(includeBoulder: true, includePlan: false, evidenceFileNames: [])

        let result = SisyphusAdapter().read(projectRootURL: projectRootURL)

        XCTAssertEqual(result.status, .parsed)
        XCTAssertNil(result.errorSummary)
        XCTAssertEqual(result.context.planName, "Watchtower MVP Native macOS App")
        XCTAssertEqual(result.context.roleHints[SessionId(rawValue: "ses_fixture_parent_123")], .parent)
        XCTAssertEqual(result.context.roleHints[SessionId(rawValue: "ses_fixture_child_456")], .child)
        XCTAssertEqual(result.context.currentTask?.statusHint, .active)
    }

    func testSisyphusFixtureExtractsPlanAndTask() throws {
        let projectRootURL = try makeProjectRoot(
            includeBoulder: true,
            includePlan: true,
            evidenceFileNames: ["task-2-discovery-fixtures.log"]
        )

        let result = SisyphusAdapter().read(projectRootURL: projectRootURL)

        XCTAssertEqual(result.status, .parsed)
        XCTAssertEqual(result.context.planName, "Watchtower MVP Native macOS App")
        XCTAssertEqual(result.context.currentTask?.title, "Implement read-only collector")
        XCTAssertEqual(result.context.currentTask?.number, 7)
        XCTAssertEqual(result.context.currentTask?.evidenceHints, ["task-2-discovery-fixtures.log"])
        XCTAssertEqual(result.context.evidenceHints, ["task-2-discovery-fixtures.log"])
    }

    func testMissingSisyphusDirectoryReturnsDegradedContext() throws {
        let projectRootURL = temporaryRootURL.appendingPathComponent("missing-sisyphus-root", isDirectory: true)
        try FileManager.default.createDirectory(at: projectRootURL, withIntermediateDirectories: true)

        let result = SisyphusAdapter().read(projectRootURL: projectRootURL)

        XCTAssertEqual(result.status, .degraded)
        XCTAssertNil(result.context.planName)
        XCTAssertNil(result.context.currentTask)
        XCTAssertEqual(result.context.roleHints, [:])
        XCTAssertEqual(result.context.sourceConfidence, 0)

        let summary = try XCTUnwrap(result.errorSummary)
        XCTAssertTrue(summary.contains("sisyphus_directory_missing"))
        XCTAssertTrue(summary.contains("source=sisyphus"))
        XCTAssertTrue(summary.contains("file=.sisyphus"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("prompt"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("tool"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("secret"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("token"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("password"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("cookie"))
    }

    func testSisyphusCorruptBoulderReturnsDegradedWithoutRawJson() throws {
        let projectRootURL = try makeProjectRoot(includeBoulder: false, includePlan: true, evidenceFileNames: [])
        let boulderURL = projectRootURL
            .appendingPathComponent(".sisyphus", isDirectory: true)
            .appendingPathComponent("boulder.json", isDirectory: false)
        try FileManager.default.copyItem(
            at: fixturesURL.appendingPathComponent("corrupt-json.json", isDirectory: false),
            to: boulderURL
        )

        let result = SisyphusAdapter().read(projectRootURL: projectRootURL)

        XCTAssertEqual(result.status, .degraded)
        XCTAssertEqual(result.context.currentTask?.title, "Implement read-only collector")

        let summary = try XCTUnwrap(result.errorSummary)
        XCTAssertTrue(summary.contains("sisyphus_boulder_unreadable_or_invalid"))
        XCTAssertTrue(summary.contains("file=boulder.json"))
        XCTAssertFalse(summary.contains("ses_fixture_parent_123"))
        XCTAssertFalse(summary.contains("/Users/fixture/watchtower"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("prompt"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("tool"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("secret"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("token"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("password"))
        XCTAssertFalse(summary.localizedCaseInsensitiveContains("cookie"))
    }

    private func makeProjectRoot(
        includeBoulder: Bool,
        includePlan: Bool,
        evidenceFileNames: [String]
    ) throws -> URL {
        let projectRootURL = temporaryRootURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let sisyphusURL = projectRootURL.appendingPathComponent(".sisyphus", isDirectory: true)
        let plansURL = sisyphusURL.appendingPathComponent("plans", isDirectory: true)
        let evidenceURL = sisyphusURL.appendingPathComponent("evidence", isDirectory: true)

        try FileManager.default.createDirectory(at: plansURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: evidenceURL, withIntermediateDirectories: true)

        if includeBoulder {
            try FileManager.default.copyItem(
                at: fixturesURL.appendingPathComponent("sisyphus-boulder-active.json", isDirectory: false),
                to: sisyphusURL.appendingPathComponent("boulder.json", isDirectory: false)
            )
        }

        if includePlan {
            try FileManager.default.copyItem(
                at: fixturesURL.appendingPathComponent("sisyphus-plan-current-task.md", isDirectory: false),
                to: plansURL.appendingPathComponent("watchtower-mvp.md", isDirectory: false)
            )
        }

        for fileName in evidenceFileNames {
            let evidenceFileURL = evidenceURL.appendingPathComponent(fileName, isDirectory: false)
            try Data("fixture evidence marker".utf8).write(to: evidenceFileURL)
        }

        return projectRootURL
    }
}

final class CommandPolicyTests: XCTestCase {
    private let parentSessionId = SessionId(rawValue: "ses_fixture_parent_123")
    private let childSessionId = SessionId(rawValue: "ses_fixture_child_456")
    private let projectPath = "/Users/fixture/watchtower"

    func testGeneratesCopyableOpencodeResumeCommand() throws {
        let command = try WatchtowerCommandPolicy.copyableResumeCommand(sessionId: parentSessionId)

        XCTAssertEqual(command.kind, .copyRecoveryCommand)
        XCTAssertEqual(command.argv, ["opencode", "-s", "ses_fixture_parent_123"])
        XCTAssertEqual(command.display, "opencode -s ses_fixture_parent_123")
        XCTAssertTrue(command.copiesToClipboard)
        XCTAssertFalse(command.requiresUserApproval)
    }

    func testRejectsShellMetacharactersAndUnknownExecutables() throws {
        let unsafeArguments = ["ses_fixture_parent_123; rm -rf /", "ses_fixture_parent_123 && whoami", "ses_fixture_parent_123 | cat", "`whoami`"]

        for unsafeArgument in unsafeArguments {
            XCTAssertThrowsError(
                try WatchtowerCommand(kind: .copyRecoveryCommand, argv: ["opencode", "-s", unsafeArgument]),
                "Expected unsafe argument to be rejected: \(unsafeArgument)"
            ) { error in
                XCTAssertEqual(error as? WatchtowerCommandValidationError, .unsafeArgument(unsafeArgument))
            }
        }

        XCTAssertThrowsError(
            try WatchtowerCommand(kind: .copyRecoveryCommand, argv: ["/bin/sh", "-c", "opencode -s ses_fixture_parent_123"])
        ) { error in
            XCTAssertEqual(error as? WatchtowerCommandValidationError, .shellExecutableRejected("/bin/sh"))
        }

        XCTAssertThrowsError(
            try WatchtowerCommand(kind: .copyRecoveryCommand, argv: ["python", "script.py"])
        ) { error in
            XCTAssertEqual(error as? WatchtowerCommandValidationError, .unknownExecutable("python"))
        }
    }

    func testParentTakeoverBlockedWhenOriginalMayStillWrite() throws {
        let gate = ParentTakeoverGate(requiresUserApproval: true, originalProcessActiveWriteRisk: true)

        XCTAssertThrowsError(
            try WatchtowerCommandPolicy.parentTakeoverCommand(sessionId: parentSessionId, gate: gate)
        ) { error in
            XCTAssertEqual(error as? WatchtowerCommandValidationError, .parentTakeoverBlockedByActiveWriteRisk)
        }
    }

    func testParentTakeoverRequiresUserApproval() throws {
        let gate = ParentTakeoverGate(requiresUserApproval: false, originalProcessActiveWriteRisk: false)

        XCTAssertThrowsError(
            try WatchtowerCommandPolicy.parentTakeoverCommand(sessionId: parentSessionId, gate: gate)
        ) { error in
            XCTAssertEqual(error as? WatchtowerCommandValidationError, .parentTakeoverRequiresApproval)
        }
    }

    func testVisibleTerminalPrefersTmuxForProjectSession() throws {
        let action = try WatchtowerCommandPolicy.visibleTerminalAction(
            projectPath: projectPath,
            sessionId: parentSessionId,
            terminalSource: .tmux
        )

        XCTAssertEqual(action.kind, .tmuxAttachOrNewWindow)
        XCTAssertEqual(action.label, "复制 tmux 命令")
        XCTAssertEqual(action.commands.map(\.kind), [.tmuxAttach, .tmuxNewWindow])
        XCTAssertEqual(action.commands.first?.argv, ["tmux", "attach-session", "-t", "ses_fixture_parent_123"])
        XCTAssertEqual(
            action.commands.last?.argv,
            ["tmux", "new-window", "-c", projectPath, "-n", "ses_fixture_parent", "opencode", "-s", "ses_fixture_parent_123"]
        )
        XCTAssertTrue(action.reason.contains("tmux"))
    }

    func testTmuxNamingRuleChangesNewWindowName() throws {
        let command = try WatchtowerCommandPolicy.tmuxNewWindowCommand(
            projectPath: projectPath,
            sessionId: parentSessionId,
            namingRule: .projectAndSession
        )

        XCTAssertEqual(command.argv[4], "-n")
        XCTAssertEqual(command.argv[5], "watchtower-ses_fixture_")
    }

    func testVisibleTerminalFallbackCopiesExecutableCommandWhenUncontrollable() throws {
        let action = try WatchtowerCommandPolicy.visibleTerminalAction(
            projectPath: projectPath,
            sessionId: childSessionId,
            terminalSource: .unknown
        )

        XCTAssertEqual(action.kind, .copiedCommandFallback)
        XCTAssertEqual(action.label, "复制可执行命令")
        XCTAssertEqual(action.commands.count, 1)
        XCTAssertEqual(action.commands.first?.argv, ["opencode", "-s", "ses_fixture_child_456"])
        XCTAssertEqual(action.commands.first?.display, "opencode -s ses_fixture_child_456")
        XCTAssertTrue(action.commands.first?.copiesToClipboard == true)
        XCTAssertTrue(action.guidance?.contains("请手动打开 Terminal") == true)
        XCTAssertTrue(action.guidance?.contains("粘贴并运行已复制的命令") == true)
    }

    func testUnknownTerminalBehaviorCanShowDetailsOnly() throws {
        let action = try WatchtowerCommandPolicy.visibleTerminalAction(
            projectPath: projectPath,
            sessionId: childSessionId,
            terminalSource: .unknown,
            unknownTerminalBehavior: .showDetailsOnly
        )

        XCTAssertEqual(action.label, "只显示详情")
        XCTAssertEqual(action.commands, [])
        XCTAssertTrue(action.reason.contains("只显示详情"))
    }

    func testUnknownTerminalBehaviorCanRequestNewTerminalPlanForProjectOnly() throws {
        let action = try WatchtowerCommandPolicy.visibleTerminalAction(
            projectPath: projectPath,
            sessionId: childSessionId,
            terminalSource: .projectOnly,
            unknownTerminalBehavior: .openNewTerminal
        )

        XCTAssertEqual(action.kind, .openProjectResumePlan)
        XCTAssertEqual(action.label, "打开项目终端")
        XCTAssertEqual(action.openPlan?.workingDirectory, projectPath)
        XCTAssertTrue(action.openPlan?.canRequestTerminalFocus == true)
    }

    func testDiagnosticSchemaRequiresApprovalForParentTakeover() throws {
        let observedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let diagnostic = WatchtowerCommandPolicy.recoveryDiagnostic(
            sessionId: parentSessionId,
            role: .parent,
            classification: .retrying,
            confidence: 0.92,
            evidence: [
                RecoveryDiagnosticEvidence(
                    source: "opencode_db",
                    summary: "18 分钟无新的 message/tool 活动",
                    observedAt: observedAt
                )
            ],
            originalProcess: RecoveryOriginalProcess(pid: 31102, state: "running", activeWriteRisk: false),
            recommendedAction: .interruptOriginalThenResumeSameSession,
            operatorMessage: "主会话疑似卡在请求重试，建议先温和中断，再用原会话恢复上下文。"
        )

        XCTAssertEqual(diagnostic.schemaVersion, "watchtower.recovery.v1")
        XCTAssertTrue(diagnostic.requiresUserApproval)
        XCTAssertEqual(diagnostic.originalProcess.activeWriteRisk, false)
        XCTAssertEqual(diagnostic.recommendedAction, .interruptOriginalThenResumeSameSession)

        let decoded = try JSONDecoder.watchtowerRecovery.decode(RecoveryDiagnostic.self, from: diagnostic.jsonData())
        XCTAssertEqual(decoded.schemaVersion, "watchtower.recovery.v1")
        XCTAssertTrue(decoded.requiresUserApproval)
        XCTAssertEqual(decoded.evidence.first?.source, "opencode_db")
    }
}

final class TerminalSourceAdapterTests: XCTestCase {
    private let parentSessionId = SessionId(rawValue: "ses_fixture_parent_123")
    private let projectPath = "/Users/fixture/watchtower"

    private var fixturesURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures", isDirectory: true)
    }

    func testTmuxFixtureMapsSessionToAttachCommand() throws {
        let result = try parseTerminalSources(specifiedSessionId: parentSessionId)

        let pane = try XCTUnwrap(result.tmuxPanes.first { $0.sessionId == parentSessionId })
        XCTAssertEqual(pane.sessionName, "watchtower-main")
        XCTAssertEqual(pane.windowIndex, 1)
        XCTAssertEqual(pane.paneIndex, 0)
        XCTAssertEqual(pane.targetDisplay, "watchtower-main:1.0")
        XCTAssertEqual(pane.currentPath, projectPath)

        let attachment = try XCTUnwrap(result.attachment(for: parentSessionId))
        XCTAssertEqual(attachment.terminalSource, .tmux)
        XCTAssertEqual(attachment.visibleTerminalAction.kind, .tmuxAttachOrNewWindow)
        XCTAssertEqual(attachment.visibleTerminalAction.commands.first?.kind, .tmuxAttach)
        XCTAssertEqual(attachment.visibleTerminalAction.commands.first?.argv, ["tmux", "attach-session", "-t", "watchtower-main"])
        XCTAssertEqual(attachment.visibleTerminalAction.commands.first?.display, "tmux attach-session -t watchtower-main (select watchtower-main:1.0)")
        XCTAssertFalse(attachment.visibleTerminalAction.commands.first?.copiesToClipboard ?? true)
    }

    func testUnknownTerminalReturnsCopyableFallback() throws {
        let result = try parseTerminalSources(
            tmuxOutput: "# source=tmux\n",
            processOutput: "# source=process\n  PID  PPID STAT COMMAND\n",
            terminalHintNames: ["unknown-terminal-session.json"],
            specifiedSessionId: parentSessionId
        )

        let attachment = try XCTUnwrap(result.attachment(for: parentSessionId))
        XCTAssertEqual(attachment.terminalSource, .unknown)
        XCTAssertEqual(attachment.process.activeWriteRisk, false)
        XCTAssertEqual(attachment.process.state, "exited")
        XCTAssertEqual(attachment.visibleTerminalAction.kind, .copiedCommandFallback)
        XCTAssertEqual(attachment.visibleTerminalAction.label, "复制恢复命令")
        XCTAssertEqual(attachment.visibleTerminalAction.commands.first?.display, "opencode -s ses_fixture_parent_123")
        XCTAssertTrue(attachment.visibleTerminalAction.commands.first?.copiesToClipboard == true)
        XCTAssertTrue(attachment.visibleTerminalAction.reason.contains("无法定位"))
        XCTAssertTrue(attachment.visibleTerminalAction.guidance?.contains("请手动打开 Terminal") == true)
    }

    func testSpecifiedProjectSessionVisibleTerminalPrefersTmux() throws {
        let tmuxResult = try parseTerminalSources(specifiedSessionId: parentSessionId)
        let tmuxAttachment = try XCTUnwrap(tmuxResult.attachment(for: parentSessionId))

        XCTAssertEqual(tmuxAttachment.terminalSource, .tmux)
        XCTAssertEqual(tmuxAttachment.visibleTerminalAction.commands.map(\.kind), [.tmuxAttach])
        XCTAssertEqual(tmuxAttachment.visibleTerminalAction.commands.first?.display, "tmux attach-session -t watchtower-main (select watchtower-main:1.0)")

        let projectOnlyResult = try parseTerminalSources(
            tmuxOutput: "# source=tmux\n",
            processOutput: "# source=process\n  PID  PPID STAT COMMAND\n",
            terminalHintNames: ["project-only-terminal.json"],
            specifiedSessionId: parentSessionId
        )
        let projectOnlyAttachment = try XCTUnwrap(projectOnlyResult.attachment(for: parentSessionId))

        XCTAssertEqual(projectOnlyAttachment.terminalSource, .projectOnly)
        XCTAssertEqual(projectOnlyAttachment.projectPath, projectPath)
        XCTAssertEqual(projectOnlyAttachment.visibleTerminalAction.kind, .openProjectResumePlan)
        XCTAssertEqual(projectOnlyAttachment.visibleTerminalAction.label, "打开项目终端")
        XCTAssertEqual(projectOnlyAttachment.visibleTerminalAction.openPlan?.workingDirectory, projectPath)
        XCTAssertEqual(projectOnlyAttachment.visibleTerminalAction.openPlan?.terminalSource, .projectOnly)
        XCTAssertFalse(projectOnlyAttachment.visibleTerminalAction.openPlan?.canRequestTerminalFocus ?? true)
        XCTAssertEqual(projectOnlyAttachment.visibleTerminalAction.commands.first?.display, "opencode -s ses_fixture_parent_123")
    }

    func testProjectOnlyFixtureProducesVisibleTerminalOpenPlan() throws {
        let result = try parseTerminalSources(
            tmuxOutput: "# source=tmux\n",
            processOutput: "# source=process\n  PID  PPID STAT COMMAND\n",
            terminalHintNames: ["project-only-terminal.json"],
            specifiedSessionId: parentSessionId
        )

        let attachment = try XCTUnwrap(result.attachment(for: parentSessionId))
        XCTAssertEqual(attachment.terminalSource, .projectOnly)
        XCTAssertEqual(attachment.projectPath, projectPath)
        XCTAssertEqual(attachment.visibleTerminalAction.kind, .openProjectResumePlan)
        XCTAssertEqual(attachment.visibleTerminalAction.label, "打开项目终端")
        XCTAssertEqual(attachment.visibleTerminalAction.openPlan?.workingDirectory, projectPath)
        XCTAssertEqual(attachment.visibleTerminalAction.openPlan?.terminalSource, .projectOnly)
        XCTAssertEqual(attachment.visibleTerminalAction.openPlan?.resumeCommand.argv, ["opencode", "-s", "ses_fixture_parent_123"])
        XCTAssertEqual(attachment.visibleTerminalAction.openPlan?.resumeCommand.display, "opencode -s ses_fixture_parent_123")
        XCTAssertFalse(attachment.visibleTerminalAction.openPlan?.canRequestTerminalFocus ?? true)
        XCTAssertEqual(attachment.visibleTerminalAction.commands.first?.argv, ["opencode", "-s", "ses_fixture_parent_123"])
        XCTAssertEqual(attachment.visibleTerminalAction.commands.first, attachment.visibleTerminalAction.openPlan?.resumeCommand)
        XCTAssertEqual(attachment.visibleTerminalAction.guidance, WatchtowerCommandPolicy.manualTerminalGuidance)
    }

    func testProcessActiveFixtureMarksWriteRiskTrueAndExitedFalse() throws {
        let result = try parseTerminalSources(specifiedSessionId: parentSessionId)
        let activeAttachment = try XCTUnwrap(result.attachment(for: parentSessionId))

        XCTAssertEqual(activeAttachment.process.pid, 51321)
        XCTAssertTrue(activeAttachment.process.activeWriteRisk)

        let exitedSessionId = SessionId(rawValue: "ses_fixture_exited_789")
        let exitedResult = try parseTerminalSources(
            tmuxOutput: "# source=tmux\n",
            processOutput: fixtureText(named: "process-list.txt"),
            specifiedSessionId: exitedSessionId
        )
        let exitedAttachment = try XCTUnwrap(exitedResult.attachment(for: exitedSessionId))

        XCTAssertEqual(exitedAttachment.process.state, "exited")
        XCTAssertFalse(exitedAttachment.process.activeWriteRisk)
    }

    private func parseTerminalSources(
        tmuxOutput: String? = nil,
        processOutput: String? = nil,
        terminalHintNames: [String] = [],
        specifiedSessionId: SessionId? = nil
    ) throws -> TerminalSourceAdapterResult {
        try TerminalSourceAdapter().parse(
            tmuxListPanesOutput: tmuxOutput ?? fixtureText(named: "tmux-list-panes.txt"),
            processListOutput: processOutput ?? fixtureText(named: "process-list.txt"),
            terminalHintJSONs: terminalHintNames.map { try fixtureData(named: $0) },
            specifiedProjectPath: projectPath,
            specifiedSessionId: specifiedSessionId
        )
    }

    private func fixtureText(named fileName: String) throws -> String {
        try String(contentsOf: fixturesURL.appendingPathComponent(fileName), encoding: .utf8)
    }

    private func fixtureData(named fileName: String) throws -> Data {
        try Data(contentsOf: fixturesURL.appendingPathComponent(fileName, isDirectory: false))
    }
}

final class SessionStateEngineTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let parentSessionId = SessionId(rawValue: "ses_fixture_parent_123")
    private let childSessionId = SessionId(rawValue: "ses_fixture_child_456")
    private let projectPath = "/Users/fixture/watchtower"

    func testStateEngineClassifiesActiveIdleSuspectStaleFromEvidence() {
        let engine = SessionStateEngine(settings: thresholdSettings, now: now)
        let cases: [(String, TimeInterval, SessionStatus, String)] = [
            ("active", 2, .active, "最近 2 分钟"),
            ("idle", 7, .idle, "已 7 分钟"),
            ("suspect", 20, .suspect, "已 20 分钟"),
            ("stale", 40, .stale, "超过设置阈值")
        ]

        for (suffix, minutesAgo, expectedStatus, expectedReasonPart) in cases {
            let sessionId = SessionId(rawValue: "ses_state_\(suffix)")
            let result = engine.evaluate(
                SessionStateEngineInput(
                    sessionId: sessionId,
                    opencodeResults: [opencodeResult(snapshot: opencodeSnapshot(sessionId: sessionId, lastActivityAt: now.addingTimeInterval(-minutesAgo * 60)))]
                )
            )

            XCTAssertEqual(result.session.status, expectedStatus)
            XCTAssertEqual(result.priority, .opencodeRecentActivity)
            XCTAssertTrue(result.reasonZhCN.contains(expectedReasonPart))
            XCTAssertFalse(result.reasonZhCN.localizedCaseInsensitiveContains("summary"))
        }
    }

    func testDisplayNameFallbackOrder() {
        let engine = SessionStateEngine(settings: thresholdSettings, now: now)
        let sessionId = SessionId(rawValue: "ses_display_fallback_abcdef")
        let opencode = opencodeSnapshot(sessionId: sessionId, title: "OpenCode 标题", projectPath: projectPath)
        let sisyphus = sisyphusResult(
            planName: "Sisyphus 计划名",
            currentTask: SisyphusTaskContext(number: 9, title: "当前任务标题", statusHint: .active),
            roleHints: [sessionId: .parent]
        )

        XCTAssertEqual(
            engine.evaluate(SessionStateEngineInput(sessionId: sessionId, userAlias: "用户别名", opencodeResults: [opencodeResult(snapshot: opencode)], sisyphusResult: sisyphus)).session.displayName,
            "用户别名"
        )
        XCTAssertEqual(
            engine.evaluate(SessionStateEngineInput(sessionId: sessionId, opencodeResults: [opencodeResult(snapshot: opencode)], sisyphusResult: sisyphus)).session.displayName,
            "OpenCode 标题"
        )
        XCTAssertEqual(
            engine.evaluate(SessionStateEngineInput(sessionId: sessionId, opencodeResults: [opencodeResult(snapshot: opencodeSnapshot(sessionId: sessionId, title: nil, projectPath: nil))], sisyphusResult: sisyphus)).session.displayName,
            "Sisyphus 计划名"
        )
        XCTAssertEqual(
            engine.evaluate(SessionStateEngineInput(sessionId: sessionId, sisyphusResult: sisyphusResult(planName: nil, currentTask: SisyphusTaskContext(number: 9, title: "当前任务标题", statusHint: .active), roleHints: [sessionId: .parent]))).session.displayName,
            "当前任务标题"
        )
        XCTAssertEqual(
            engine.evaluate(SessionStateEngineInput(sessionId: sessionId, terminalResult: terminalResult(sessionId: sessionId, projectPath: projectPath, state: "exited"))).session.displayName,
            "watchtower"
        )
        XCTAssertEqual(
            engine.evaluate(SessionStateEngineInput(sessionId: sessionId)).session.displayName,
            "ses_display_"
        )
    }

    func testEngineCoversRequiredNonAgeStatesAndChineseLabels() {
        let engine = SessionStateEngine(settings: thresholdSettings, now: now)
        let explicitStates: [(SessionStatus, String)] = [
            (.blocked, "等待输入"),
            (.completed, "已经完成"),
            (.needsHuman, "需要你确认"),
            (.degraded, "来源不可读")
        ]

        for (status, reasonPart) in explicitStates {
            let sessionId = SessionId(rawValue: "ses_explicit_\(status.rawValue.lowercased())")
            let result = engine.evaluate(
                SessionStateEngineInput(
                    sessionId: sessionId,
                    opencodeResults: [opencodeResult(snapshot: opencodeSnapshot(sessionId: sessionId, statusHint: status, lastActivityAt: now))]
                )
            )

            XCTAssertEqual(result.session.status, status)
            XCTAssertFalse(result.statusLabelZhCN.isEmpty)
            XCTAssertTrue(result.reasonZhCN.contains(reasonPart))
        }

        let orphaned = engine.evaluate(
            SessionStateEngineInput(
                sessionId: childSessionId,
                sisyphusResult: sisyphusResult(status: .degraded, planName: nil, currentTask: nil, roleHints: [childSessionId: .child]),
                terminalResult: terminalResult(sessionId: childSessionId, projectPath: projectPath, state: "exited")
            )
        )

        XCTAssertEqual(orphaned.session.status, .orphaned)
        XCTAssertEqual(orphaned.statusLabelZhCN, "主会话不可见")
        XCTAssertTrue(orphaned.reasonZhCN.contains("子会话"))
    }

    func testEvidencePriorityPrefersOpenCodeThenSisyphusThenTerminal() {
        let engine = SessionStateEngine(settings: thresholdSettings, now: now)
        let sisyphus = sisyphusResult(
            planName: "Watchtower MVP Native macOS App",
            currentTask: SisyphusTaskContext(number: 9, title: "Task", statusHint: .completed),
            roleHints: [parentSessionId: .parent]
        )
        let terminal = terminalResult(sessionId: parentSessionId, projectPath: projectPath, state: "exited")
        let result = engine.evaluate(
            SessionStateEngineInput(
                sessionId: parentSessionId,
                opencodeResults: [opencodeResult(snapshot: opencodeSnapshot(sessionId: parentSessionId, statusHint: .active, lastActivityAt: now.addingTimeInterval(-40 * 60)))],
                sisyphusResult: sisyphus,
                terminalResult: terminal,
                terminalOutputHints: [SessionTerminalOutputHint(sessionId: parentSessionId, text: "retry timeout", observedAt: now.addingTimeInterval(-45 * 60))]
            )
        )

        XCTAssertEqual(result.priority, .opencodeRecentActivity)
        XCTAssertEqual(result.session.status, .stale)
        XCTAssertEqual(result.session.evidence.first?.source, .opencode)
    }

    func testTerminalRetryTextAloneDoesNotMarkParentStale() {
        let engine = SessionStateEngine(settings: thresholdSettings, now: now)
        let result = engine.evaluate(
            SessionStateEngineInput(
                sessionId: parentSessionId,
                sisyphusResult: sisyphusResult(status: .degraded, planName: nil, currentTask: nil, roleHints: [parentSessionId: .parent]),
                terminalOutputHints: [SessionTerminalOutputHint(sessionId: parentSessionId, text: "request retry timeout retry", observedAt: now.addingTimeInterval(-120 * 60))]
            )
        )

        XCTAssertEqual(result.priority, .terminalOutputHint)
        XCTAssertEqual(result.session.role, .parent)
        XCTAssertEqual(result.session.status, .suspect)
        XCTAssertNotEqual(result.session.status, .stale)
        XCTAssertFalse(result.reasonZhCN.contains("超过设置阈值"))
    }

    private var thresholdSettings: WatchtowerSettings {
        var settings = WatchtowerSettings.default
        settings.thresholds = Thresholds(idleThresholdMinutes: 5, suspectThresholdMinutes: 15, staleThresholdMinutes: 30)
        return settings
    }

    private func opencodeSnapshot(
        sessionId: SessionId,
        title: String? = "实现 Watchtower MVP",
        projectPath: String? = "/Users/fixture/watchtower",
        statusHint: SessionStatus = .active,
        lastActivityAt: Date? = nil
    ) -> OpenCodeSessionSnapshot {
        OpenCodeSessionSnapshot(
            id: sessionId,
            title: title,
            projectPath: projectPath,
            projectName: projectPath.map { URL(fileURLWithPath: $0).lastPathComponent },
            lastActivityAt: lastActivityAt,
            roleHint: .parent,
            statusHint: statusHint,
            terminalInfo: OpenCodeTerminalInfo(source: .tmux, sessionName: "watchtower-main", windowIndex: 1, paneIndex: 0),
            rawSourceConfidence: 0.95
        )
    }

    private func opencodeResult(snapshot: OpenCodeSessionSnapshot?) -> OpenCodeSessionSourceResult {
        OpenCodeSessionSourceResult(
            status: snapshot == nil ? .degraded : .parsed,
            candidate: OpenCodeSessionSourceCandidate(metadataURL: URL(fileURLWithPath: "/tmp/fixture.json"), sourceDescription: "test"),
            session: snapshot,
            errorSummary: snapshot == nil ? "opencode_metadata_unreadable_or_invalid" : nil,
            rawSourceConfidence: snapshot?.rawSourceConfidence ?? 0
        )
    }

    private func sisyphusResult(
        status: SisyphusSourceStatus = .parsed,
        planName: String?,
        currentTask: SisyphusTaskContext?,
        roleHints: [SessionId: SessionRole],
        evidenceHints: [String] = []
    ) -> SisyphusAdapterResult {
        SisyphusAdapterResult(
            status: status,
            context: SisyphusPlanContext(
                projectRootPath: projectPath,
                planName: planName,
                currentTask: currentTask,
                roleHints: roleHints,
                evidenceHints: evidenceHints,
                sourceConfidence: status == .parsed ? 0.85 : 0.35
            ),
            errorSummary: status == .parsed ? nil : "sisyphus_context_unavailable"
        )
    }

    private func terminalResult(sessionId: SessionId, projectPath: String, state: String) -> TerminalSourceAdapterResult {
        let process = TerminalProcessSnapshot(
            pid: state == "exited" ? nil : 51321,
            ppid: nil,
            state: state,
            commandLine: "opencode -s \(sessionId.rawValue)",
            sessionId: sessionId,
            activeWriteRisk: state != "exited"
        )
        let action = try! WatchtowerCommandPolicy.visibleTerminalAction(projectPath: projectPath, sessionId: sessionId, terminalSource: .projectOnly)
        let attachment = TerminalSessionAttachment(
            sessionId: sessionId,
            terminalSource: .projectOnly,
            projectPath: projectPath,
            tmuxPane: nil,
            process: process,
            visibleTerminalAction: action
        )
        return TerminalSourceAdapterResult(tmuxPanes: [], processes: [process], terminalHints: [], attachments: [attachment])
    }
}

final class WatchdogTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testWatchdogRefreshUsesSettingsThresholds() {
        var settings = WatchtowerSettings.default
        settings.thresholds = Thresholds(idleThresholdMinutes: 3, suspectThresholdMinutes: 6, staleThresholdMinutes: 9)
        let loop = WatchdogRefreshLoop(settings: settings)
        let sessionId = SessionId(rawValue: "ses_watchdog_stale_123")
        let snapshot = loop.refresh(
            inputs: [
                SessionStateEngineInput(
                    sessionId: sessionId,
                    opencodeResults: [opencodeResult(sessionId: sessionId, lastActivityAt: now.addingTimeInterval(-10 * 60))]
                )
            ],
            now: now
        )

        XCTAssertEqual(snapshot.results.first?.session.status, .stale)
        XCTAssertEqual(snapshot.nextRefreshIntervalSeconds, 60)
        XCTAssertTrue(snapshot.thresholdSummaryZhCN.contains("空闲 3 分钟"))
        XCTAssertTrue(snapshot.thresholdSummaryZhCN.contains("停滞 9 分钟"))
    }

    func testWatchdogRefreshIntervalIsClampedAndDeterministic() {
        var fastSettings = WatchtowerSettings.default
        fastSettings.thresholds = Thresholds(idleThresholdMinutes: 0, suspectThresholdMinutes: 2, staleThresholdMinutes: 3)
        XCTAssertEqual(WatchdogRefreshLoop.nextRefreshIntervalSeconds(settings: fastSettings), 20)

        var slowSettings = WatchtowerSettings.default
        slowSettings.thresholds = Thresholds(idleThresholdMinutes: 30, suspectThresholdMinutes: 60, staleThresholdMinutes: 120)
        XCTAssertEqual(WatchdogRefreshLoop.nextRefreshIntervalSeconds(settings: slowSettings), 300)
    }

    private func opencodeResult(sessionId: SessionId, lastActivityAt: Date) -> OpenCodeSessionSourceResult {
        OpenCodeSessionSourceResult(
            status: .parsed,
            candidate: OpenCodeSessionSourceCandidate(metadataURL: URL(fileURLWithPath: "/tmp/watchdog.json"), sourceDescription: "watchdog-test"),
            session: OpenCodeSessionSnapshot(
                id: sessionId,
                title: "Watchdog Test",
                projectPath: "/Users/fixture/watchtower",
                projectName: "watchtower",
                lastActivityAt: lastActivityAt,
                roleHint: .parent,
                statusHint: .discovered,
                terminalInfo: OpenCodeTerminalInfo(source: .tmux, sessionName: "watchtower-main", windowIndex: 1, paneIndex: 0),
                rawSourceConfidence: 0.95
            ),
            errorSummary: nil,
            rawSourceConfidence: 0.95
        )
    }
}

private extension JSONDecoder {
    static var watchtowerRecovery: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

final class SettingsTests: XCTestCase {
    private var projectRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var settingsTestRootURL: URL {
        projectRootURL
            .appendingPathComponent(".sisyphus", isDirectory: true)
            .appendingPathComponent("tmp", isDirectory: true)
            .appendingPathComponent("watchtower-settings-test", isDirectory: true)
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        try removeSettingsTestRootIfPresent()
    }

    override func tearDownWithError() throws {
        try removeSettingsTestRootIfPresent()
        try super.tearDownWithError()
    }

    func testDefaultSettingsAreSafeAndChineseFirst() {
        let settings = WatchtowerSettings.default

        XCTAssertEqual(settings.language, "zh-CN")
        XCTAssertEqual(settings.appearance, .system)
        XCTAssertEqual(settings.accentColor, .cyan)
        XCTAssertFalse(settings.compactMode)
        XCTAssertEqual(settings.menuBarDisplayMode, .iconOnly)
        XCTAssertEqual(settings.projectScope.whitelist, [])
        XCTAssertEqual(settings.projectScope.ignoreList, [])
        XCTAssertEqual(settings.projectScope.aliases, [:])
        XCTAssertTrue(settings.automaticProjectDiscovery)
        XCTAssertEqual(settings.terminalPreference, .tmuxFirst)
        XCTAssertEqual(settings.tmuxNamingRule, .reuseDiscoveredPane)
        XCTAssertEqual(settings.unknownTerminalBehavior, .copyCommand)
        XCTAssertEqual(settings.thresholds.idleThresholdMinutes, 5)
        XCTAssertEqual(settings.thresholds.suspectThresholdMinutes, 15)
        XCTAssertEqual(settings.thresholds.staleThresholdMinutes, 30)
        XCTAssertFalse(settings.childAutoDiagnose)
        XCTAssertEqual(settings.childAutoRelaunchPolicy, .off)
        XCTAssertEqual(settings.childMaxRetries, 1)
        XCTAssertEqual(settings.parentRecoveryPolicy, .remindOnly)
        XCTAssertTrue(settings.parentTakeoverRequiresConfirmation)
        XCTAssertEqual(settings.notificationLevel, .standard)
        XCTAssertEqual(settings.notificationTypes, WatchtowerNotificationType.allCases)
        XCTAssertEqual(settings.doNotDisturb, .disabled)
        XCTAssertEqual(settings.auditRetentionDays, 14)
        XCTAssertTrue(settings.diagnosticExportEnabled)
        XCTAssertTrue(settings.historyCleanupEnabled)
        XCTAssertFalse(settings.lanDashboardEnabled)
        XCTAssertEqual(settings.lanBindAddress, "127.0.0.1")
        XCTAssertTrue(settings.lanTokenEnabled)
    }

    func testSettingsRoundTripPersistsUnderInjectedRoot() throws {
        var settings = WatchtowerSettings.default
        settings.compactMode = true
        settings.projectScope = ProjectScope(
            whitelist: ["/Users/fixture/watchtower"],
            ignoreList: ["/Users/fixture/watchtower/.build"],
            aliases: ["/Users/fixture/watchtower": "控制塔"]
        )
        settings.automaticProjectDiscovery = false
        settings.menuBarDisplayMode = .iconWithIssueCount
        settings.tmuxNamingRule = .projectAndSession
        settings.unknownTerminalBehavior = .openNewTerminal
        settings.notificationTypes = [.stale, .needsHuman]
        settings.doNotDisturb = DoNotDisturbSchedule(enabled: true, startTime: "23:00", endTime: "07:30")
        settings.diagnosticExportEnabled = false
        settings.historyCleanupEnabled = false
        settings.thresholds = Thresholds(
            idleThresholdMinutes: 7,
            suspectThresholdMinutes: 17,
            staleThresholdMinutes: 31
        )

        let store = WatchtowerSettingsStore(storageRoot: settingsTestRootURL)
        try store.save(settings)

        XCTAssertEqual(store.settingsFileURL, settingsTestRootURL.appendingPathComponent("settings.json"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.settingsFileURL.path))

        let result = store.load()
        XCTAssertNil(result.recoveryNotice)
        XCTAssertEqual(result.settings, settings)
    }

    func testOlderSettingsJSONDefaultsNewMVPFields() throws {
        let store = WatchtowerSettingsStore(storageRoot: settingsTestRootURL)
        try FileManager.default.createDirectory(at: settingsTestRootURL, withIntermediateDirectories: true)
        try Data("""
        {
          "language" : "zh-CN",
          "appearance" : "dark",
          "accentColor" : "cyan",
          "compactMode" : true,
          "projectScope" : { "whitelist" : ["/Users/fixture/watchtower"], "ignoreList" : [] },
          "terminalPreference" : "tmuxFirst",
          "thresholds" : { "idleThresholdMinutes" : 7, "suspectThresholdMinutes" : 17, "staleThresholdMinutes" : 31 },
          "childAutoDiagnose" : false,
          "childAutoRelaunchPolicy" : "off",
          "childMaxRetries" : 1,
          "parentRecoveryPolicy" : "remindOnly",
          "parentTakeoverRequiresConfirmation" : true,
          "notificationLevel" : "standard",
          "auditRetentionDays" : 14,
          "lanDashboardEnabled" : false,
          "lanBindAddress" : "127.0.0.1",
          "lanTokenEnabled" : true
        }
        """.utf8).write(to: store.settingsFileURL)

        let loaded = store.load().settings

        XCTAssertEqual(loaded.projectScope.aliases, [:])
        XCTAssertTrue(loaded.automaticProjectDiscovery)
        XCTAssertEqual(loaded.menuBarDisplayMode, .iconOnly)
        XCTAssertEqual(loaded.tmuxNamingRule, .reuseDiscoveredPane)
        XCTAssertEqual(loaded.unknownTerminalBehavior, .copyCommand)
        XCTAssertEqual(loaded.notificationTypes, WatchtowerNotificationType.allCases)
        XCTAssertEqual(loaded.doNotDisturb, .disabled)
        XCTAssertTrue(loaded.diagnosticExportEnabled)
        XCTAssertTrue(loaded.historyCleanupEnabled)
    }

    func testNotificationTypesAndDoNotDisturbControlDeliveryDecision() {
        var settings = WatchtowerSettings.default
        settings.notificationTypes = [.stale]
        settings.doNotDisturb = DoNotDisturbSchedule(enabled: true, startTime: "22:00", endTime: "08:00")

        XCTAssertTrue(settings.shouldNotify(type: .stale, at: "21:59"))
        XCTAssertFalse(settings.shouldNotify(type: .stale, at: "23:00"))
        XCTAssertFalse(settings.shouldNotify(type: .needsHuman, at: "21:00"))

        settings.notificationLevel = .quiet
        XCTAssertFalse(settings.shouldNotify(type: .stale, at: "21:00"))
    }

    func testCorruptSettingsFallsBackToDefaultsAndRecoveryNotice() throws {
        let store = WatchtowerSettingsStore(storageRoot: settingsTestRootURL)
        try FileManager.default.createDirectory(at: settingsTestRootURL, withIntermediateDirectories: true)
        try Data("{ corrupt settings json".utf8).write(to: store.settingsFileURL)

        let result = store.load()

        XCTAssertEqual(result.settings, .default)
        XCTAssertEqual(result.recoveryNotice?.reason, "settings_json_unreadable_or_invalid")
        XCTAssertEqual(result.recoveryNotice?.settingsPath, store.settingsFileURL.path)
        XCTAssertFalse(result.recoveryNotice?.reason.contains("corrupt settings json") ?? true)
    }

    func testDefaultSettingsPathUsesApplicationSupportWatchtower() {
        let root = WatchtowerSettingsStore.defaultStorageRoot()

        XCTAssertTrue(root.path.hasSuffix("Library/Application Support/Watchtower"))
        XCTAssertEqual(
            WatchtowerSettingsStore(storageRoot: root).settingsFileURL.lastPathComponent,
            "settings.json"
        )
    }

    private func removeSettingsTestRootIfPresent() throws {
        if FileManager.default.fileExists(atPath: settingsTestRootURL.path) {
            try FileManager.default.removeItem(at: settingsTestRootURL)
        }
    }
}

final class AuditTests: XCTestCase {
    private var projectRootURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var auditTestRootURL: URL {
        projectRootURL
            .appendingPathComponent(".sisyphus", isDirectory: true)
            .appendingPathComponent("tmp", isDirectory: true)
            .appendingPathComponent("watchtower-audit-test", isDirectory: true)
    }

    private var auditFileURL: URL {
        auditTestRootURL
            .appendingPathComponent("audit", isDirectory: true)
            .appendingPathComponent("watchtower-audit.jsonl", isDirectory: false)
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        try removeAuditTestRootIfPresent()
    }

    func testAuditWritesJsonLines() throws {
        let auditLog = WatchtowerAuditLog(storageRoot: auditTestRootURL)
        let firstTimestamp = Date(timeIntervalSince1970: 1_800_000_000)
        let secondTimestamp = firstTimestamp.addingTimeInterval(60)

        try auditLog.append(
            type: .appLaunched,
            summary: "Watchtower started",
            metadata: ["source": "status_item"],
            timestamp: firstTimestamp
        )
        try auditLog.append(
            type: .sessionDiscovered,
            summary: "Discovered fixture session",
            metadata: ["sessionId": "ses_fixture_parent_123"],
            timestamp: secondTimestamp
        )

        XCTAssertEqual(auditLog.auditFileURL, auditFileURL)
        let events = try readAuditEvents()

        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.map(\.type), [.appLaunched, .sessionDiscovered])
        XCTAssertEqual(events.first?.metadata["source"], "status_item")
        XCTAssertEqual(events.last?.metadata["sessionId"], "ses_fixture_parent_123")
    }

    func testAuditRedactsSecrets() throws {
        let auditLog = WatchtowerAuditLog(storageRoot: auditTestRootURL)
        let unsafeSummary = """
        OPENAI_API_KEY=fake sk-test-secret password=fake cookie=fake
        -----BEGIN OPENSSH PRIVATE KEY-----
        fake-key-body
        -----END OPENSSH PRIVATE KEY-----
        """

        try auditLog.append(
            type: .diagnosticCompleted,
            summary: unsafeSummary,
            metadata: [
                "prompt": "Complete prompt text must not be retained",
                "toolArgs": "{\"command\":\"unsafe complete args\"}",
                "safeContext": "token fake-token-value"
            ],
            timestamp: Date(timeIntervalSince1970: 1_800_000_000)
        )

        let output = try String(contentsOf: auditFileURL, encoding: .utf8)

        XCTAssertTrue(output.contains("[REDACTED]"))
        XCTAssertFalse(output.contains("sk-test-secret"))
        XCTAssertFalse(output.contains("OPENAI_API_KEY"))
        XCTAssertFalse(output.contains("password="))
        XCTAssertFalse(output.contains("cookie="))
        XCTAssertFalse(output.contains("BEGIN OPENSSH PRIVATE KEY"))
        XCTAssertFalse(output.contains("Complete prompt text must not be retained"))
        XCTAssertFalse(output.contains("unsafe complete args"))
    }

    func testAuditRetentionPrunesOldEventsAndPreservesCurrentEntries() throws {
        let auditLog = WatchtowerAuditLog(storageRoot: auditTestRootURL)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let stale = now.addingTimeInterval(-15 * 24 * 60 * 60)

        try auditLog.append(
            type: .statusChanged,
            summary: "Old status change",
            timestamp: stale
        )
        try auditLog.append(
            type: .staleDetected,
            summary: "Current stale signal",
            settings: .default,
            timestamp: now
        )

        let events = try readAuditEvents()

        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.type, .staleDetected)
        XCTAssertEqual(events.first?.summary, "Current stale signal")
    }

    func testHistoryCleanupSettingCanDisableRetentionPruning() throws {
        let auditLog = WatchtowerAuditLog(storageRoot: auditTestRootURL)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let stale = now.addingTimeInterval(-15 * 24 * 60 * 60)
        var settings = WatchtowerSettings.default
        settings.auditRetentionDays = 1
        settings.historyCleanupEnabled = false

        try auditLog.append(type: .statusChanged, summary: "Old status change", settings: settings, timestamp: stale)
        try auditLog.append(type: .staleDetected, summary: "Current stale signal", settings: settings, timestamp: now)

        let events = try readAuditEvents()

        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events.map(\.summary), ["Old status change", "Current stale signal"])
    }

    private func readAuditEvents() throws -> [AuditEvent] {
        let output = try String(contentsOf: auditFileURL, encoding: .utf8)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        return try output.split(separator: "\n").map { line in
            try decoder.decode(AuditEvent.self, from: Data(line.utf8))
        }
    }

    private func removeAuditTestRootIfPresent() throws {
        if FileManager.default.fileExists(atPath: auditTestRootURL.path) {
            try FileManager.default.removeItem(at: auditTestRootURL)
        }
    }
}
