import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Round 3 item 5: a terminal pill shows the Claude sparkle while Claude Code is its tab's foreground job, the running
/// dot for any other job. The per-tab flag comes from the project rail's own probe round (no second loop) and uses the
/// rail's Claude rule.
@MainActor
struct TerminalPillClaudeTests {
    private let fixture = WorkspaceFixture()
    private let project = URL(filePath: "/projects/pill", directoryHint: .isDirectory)

    @Test func markResolvesEachAgentRunningExitedAndNone() {
        #expect(TerminalPillMark.resolve(hasExited: false, isRunning: true, agent: .claude) == .agent(.claude))
        #expect(TerminalPillMark.resolve(hasExited: false, isRunning: true, agent: .codex) == .agent(.codex))
        #expect(TerminalPillMark.resolve(hasExited: false, isRunning: true, agent: nil) == .running)
        #expect(TerminalPillMark.resolve(hasExited: true, isRunning: false, agent: .codex) == .exited)
        #expect(TerminalPillMark.resolve(hasExited: false, isRunning: false, agent: .claude) == .none)
    }

    private func makeRegistry(loader: ShellEnvironmentLoader) -> WorkspaceRegistry {
        let fixture = fixture
        let registry = WorkspaceRegistry(
            store: fixture.store, logger: Logger(subsystem: "kite.tests", category: "TerminalPillClaudeTests")
        ) { project in
            fixture.makeWorkspace(project: project.url, loader: loader)
        }
        _ = registry.workspace(for: Project(url: project))
        return registry
    }

    /// The rail's probe round marks exactly the Claude tabs: by executable name, by TerminalKit's path flag; a tab
    /// running another job (or idle) is not marked, and a later round clears a tab whose Claude ended.
    @Test func railProbeRoundMarksClaudeTabs() async throws {
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let registry = makeRegistry(loader: loader)
        let terminal = try #require(registry.existingWorkspace(for: project)).terminal
        await loader.load()
        await terminal.activate()
        terminal.newTab()
        terminal.newTab()
        terminal.newTab()
        let sessions = fixture.sessionProvider.sessions
        try #require(sessions.count == 4)
        let ids = terminal.tabs.map(\.id)
        sessions[0].foregroundActivityResult = .running(processNames: ["claude"])
        sessions[1].foregroundActivityResult = .running(processNames: ["2.1.3"], includesClaude: true)
        sessions[2].foregroundActivityResult = .running(processNames: ["node"])
        _ = await registry.terminalActivities(for: project)
        #expect(terminal.claudeTabIDs == [ids[0], ids[1]])
        #expect(terminal.isClaudeTab(ids[0]) && terminal.isClaudeTab(ids[1]))
        #expect(!terminal.isClaudeTab(ids[2]) && !terminal.isClaudeTab(ids[3]))

        sessions[0].foregroundActivityResult = .idle
        _ = await registry.terminalActivities(for: project)
        #expect(terminal.claudeTabIDs == [ids[1]])
    }

    /// The rule is the rail's, case-insensitive on the name.
    @Test func busyTabMappingUsesTheRailRule() {
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let terminal = fixture.makeWorkspace(project: project, loader: loader).terminal
        let claude = UUID()
        let upper = UUID()
        let node = UUID()
        terminal.noteForegroundActivity([
            TerminalBusyTab(tabID: claude, title: "a", processNames: ["claude"]),
            TerminalBusyTab(tabID: upper, title: "b", processNames: ["Claude"]),
            TerminalBusyTab(tabID: node, title: "c", processNames: ["node", "npm"]),
        ])
        #expect(terminal.claudeTabIDs == [claude, upper])
        terminal.noteForegroundActivity([])
        #expect(terminal.claudeTabIDs.isEmpty)
    }
}
