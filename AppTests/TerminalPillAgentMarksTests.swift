import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Step 50 A2 and A3 marks: the working ring and the "needs you" mark per state (pure, then through the view model's
/// real state from fake sessions), their VoiceOver labels in English and Vietnamese, a Codex tab's sparkle, and the
/// rail tile's "needs you".
@MainActor
struct TerminalPillAgentMarksTests {
    private let workspaces = WorkspaceFixture()
    private let project = URL(filePath: "/projects/marks", directoryHint: .isDirectory)
    private let loader: ShellEnvironmentLoader

    init() {
        loader = ShellEnvironmentLoader(provider: workspaces.provider)
    }

    // MARK: Pure

    @Test func theRingShowsOnlyWhileWorkingAroundAMark() {
        let working = TerminalAgentState.working(progress: 40)
        #expect(TerminalPillAgentMarks.working(state: working, mark: .agent(.claude)) == .init(progress: 40))
        #expect(TerminalPillAgentMarks.working(state: .working(progress: nil), mark: .running) == .init(progress: nil))
        #expect(TerminalPillAgentMarks.working(state: working, mark: .exited) == nil)
        #expect(TerminalPillAgentMarks.working(state: working, mark: .none) == nil)
        #expect(TerminalPillAgentMarks.working(state: .idle, mark: .agent(.claude)) == nil)
        #expect(TerminalPillAgentMarks.working(state: .needsAttention, mark: .agent(.claude)) == nil)
    }

    @Test(arguments: [
        (
            "en",
            "Claude running",
            "Codex running",
            "Running, Working",
            "Codex running, Working, 40%",
            "Needs you",
            "Bell rang"
        ),
        (
            "vi",
            "Claude đang chạy",
            "Codex đang chạy",
            "Đang chạy, Đang xử lý",
            "Codex đang chạy, Đang xử lý, 40%",
            "Đang chờ bạn",
            "Chuông đã reo"
        ),
    ])
    func voiceOverSaysTheState(
        language: String, claude: String, codex: String, running: String, progress: String, needsYou: String,
        bell: String
    ) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let label = { (mark: TerminalPillMark, working: TerminalPillAgentMarks.Working?) in
            TerminalPillAgentMarks.markLabel(mark: mark, working: working, bundle: bundle, locale: locale)
        }
        #expect(label(.agent(.claude), nil) == claude)
        #expect(label(.agent(.codex), nil) == codex)
        #expect(label(.running, .init(progress: nil)) == running)
        #expect(label(.agent(.codex), .init(progress: 40)) == progress)
        #expect(label(.none, nil) == nil)
        let attention = { (marked: Bool, state: TerminalAgentState) in
            TerminalPillAgentMarks.attentionLabel(bellMarked: marked, state: state, bundle: bundle, locale: locale)
        }
        #expect(attention(false, .needsAttention) == needsYou)
        #expect(attention(true, .needsAttention) == needsYou)
        #expect(attention(true, .idle) == bell)
        #expect(attention(false, .working(progress: nil)) == nil)
    }

    // MARK: Through the view model

    @Test func theTabsStateDrivesTheMarks() async throws {
        let fixture = TerminalTestFixture()
        let sessions = (0 ..< 3).map { _ in FakeTerminalSession(title: "tab") }
        fixture.sessionProvider.queued = sessions
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        terminal.newTab()
        terminal.newTab()
        try terminal.select(id: #require(terminal.tabs.first).id)
        sessions[1].simulateAgentSignal(.progress(.indeterminate))
        sessions[2].simulateAgentSignal(.attention(TerminalAgentMessage(title: nil, body: "Approve?")))
        let marks = terminal.tabs.map { tab in
            let mark = TerminalPillMark.resolve(hasExited: tab.hasExited, isRunning: tab.isRunning, agent: nil)
            return (
                TerminalPillAgentMarks.working(state: tab.agentState, mark: mark),
                TerminalPillAgentMarks.attentionLabel(bellMarked: tab.bell.isMarked, state: tab.agentState)
            )
        }
        #expect(marks[0].0 == nil && marks[0].1 == nil)
        #expect(marks[1].0 == .init(progress: nil) && marks[1].1 == nil)
        #expect(marks[2].0 == nil && marks[2].1 != nil)
        terminal.terminateAll()
    }

    // MARK: Codex and the rail

    private func makeRegistry() -> WorkspaceRegistry {
        let workspaces = workspaces
        let loader = loader
        let registry = WorkspaceRegistry(
            store: workspaces.store, logger: Logger(subsystem: "kite.tests", category: "TerminalPillAgentMarksTests")
        ) { project in
            workspaces.makeWorkspace(project: project.url, loader: loader)
        }
        _ = registry.workspace(for: Project(url: project))
        return registry
    }

    /// A Codex tab gets the sparkle (by TerminalKit's path flag or its name) and the rail's AI state, named Codex.
    @Test func aCodexTabGetsTheSparkleAndTheRailState() async throws {
        let registry = makeRegistry()
        let terminal = try #require(registry.existingWorkspace(for: project)).terminal
        await loader.load()
        await terminal.activate()
        terminal.newTab()
        terminal.newTab()
        let sessions = workspaces.sessionProvider.sessions
        try #require(sessions.count == 3)
        sessions[0].foregroundActivityResult = .running(processNames: ["node", "codex-aarch64"], includesCodex: true)
        sessions[1].foregroundActivityResult = .running(processNames: ["Codex"])
        sessions[2].foregroundActivityResult = .running(processNames: ["vim"])
        let activities = await registry.terminalActivities(for: project)
        let ids = terminal.tabs.map(\.id)
        #expect(terminal.agentKind(ofTab: ids[0]) == .codex)
        #expect(terminal.agentKind(ofTab: ids[1]) == .codex)
        #expect(terminal.agentKind(ofTab: ids[2]) == nil)
        #expect(!terminal.isClaudeTab(ids[0]))
        let activity = ProjectRailTerminalActivity(activities: activities)
        #expect(activity.status.claude == .running)
        #expect(activity.status.agent == .codex)
        #expect(activity.foregroundProcess == "codex")
        terminal.terminateAll()
    }

    @Test func claudeWinsWhenBothRun() {
        let status = ProjectTerminalStatus(activities: [
            .running(processNames: ["codex"], includesCodex: true), .running(processNames: ["claude"]),
        ])
        #expect(status.agent == .claude)
        #expect(ProjectTerminalStatus(isTerminalRunning: true, claude: .running).agent == .claude)
        #expect(ProjectTerminalStatus(isTerminalRunning: true, claude: .none, agent: .codex).agent == nil)
    }

    /// Any tab that needs the user puts "needs you" on the project's tile: the bell badge, its own VoiceOver part and
    /// hint line; it goes once the tab is seen.
    @Test func theRailTileShowsNeedsYou() async throws {
        let registry = makeRegistry()
        let terminal = try #require(registry.existingWorkspace(for: project)).terminal
        await loader.load()
        await terminal.activate()
        terminal.newTab()
        try terminal.select(id: #require(terminal.tabs.first).id)
        #expect(registry.railSnapshot(for: project)?.needsAttention == false)
        let session = try #require(workspaces.sessionProvider.sessions.last)
        session.simulateAgentSignal(.attention(TerminalAgentMessage(title: nil, body: "Approve?")))
        let snapshot = try #require(registry.railSnapshot(for: project))
        #expect(snapshot.needsAttention)
        let item = ProjectRailItem(url: project, snapshot: snapshot, terminal: .idle)
        #expect(item.showsAttentionMark)
        #expect(ProjectRailBadge.badges(for: item).map(\.kind) == [.bell])
        #expect(ProjectRailGlyph.glyphs(for: item) == [.bell])
        let bundle = try LocalizationBundle.bundle(for: "en")
        let locale = Locale(identifier: "en")
        #expect(ProjectRailAccessibility.value(for: item, isCurrent: false, bundle: bundle, locale: locale)
            == "a terminal needs you")
        #expect(ProjectRailAccessibility.popoverLines(for: item, bundle: bundle, locale: locale).last?.text
            == "A terminal needs you")
        #expect(ProjectRailGlyph.bell.help(for: item, bundle: bundle, locale: locale) == "A terminal needs you")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ProjectRailAccessibility.value(
            for: item, isCurrent: false, bundle: vietnamese, locale: Locale(identifier: "vi")
        ) == "một terminal đang chờ bạn")

        try terminal.select(id: #require(terminal.tabs.last).id)
        #expect(registry.railSnapshot(for: project)?.needsAttention == false, "seen")
        terminal.terminateAll()
    }

    @Test(arguments: [("en", "Codex running"), ("vi", "Codex đang chạy")])
    func theRailNamesCodex(language: String, text: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let item = ProjectRailItem(
            url: project, snapshot: ProjectRailSnapshot(branch: nil, changedFileCount: 0),
            terminal: ProjectTerminalStatus(isTerminalRunning: true, claude: .running, agent: .codex)
        )
        #expect(ProjectRailAccessibility.popoverLines(for: item, bundle: bundle, locale: locale).last?.text == text)
        #expect(ProjectRailGlyph.claude.help(for: item, bundle: bundle, locale: locale) == text)
        #expect(ProjectRailAccessibility.value(for: item, isCurrent: false, bundle: bundle, locale: locale)
            .hasSuffix(text))
    }
}
