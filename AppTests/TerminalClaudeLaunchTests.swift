import CoreKit
import Foundation
@testable import Kite
import Testing

/// Which lines start Claude Code with Kite's status line recorder (`--settings`): New AI Session, the coordinator and
/// Resume; never Codex, the Custom command, or any line when there is no settings file. Fakes only.
@MainActor
struct TerminalClaudeLaunchTests {
    private static let file = URL(filePath: "/Support/kite/StatusLine/0a1b.json")
    private nonisolated static let option = "--settings /Support/kite/StatusLine/0a1b.json"
    private nonisolated static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private let fixture = TerminalTestFixture()

    private func started(_ viewModel: TerminalTabsViewModel) -> String? {
        let session = fixture.session(of: viewModel.selectedTab)
        return session?.replacedStartupCommand ?? session?.configuration?.startupCommand
    }

    @Test func aNewSessionAndTheCoordinatorRecord() async {
        fixture.claudeLaunch.setFile(Self.file)
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startAISession(agent: .claudeCode)
        #expect(started(viewModel) == "claude \(Self.option) --name kite")
        await viewModel.startCoordinatorSession(line: "claude --name agent-tong --add-dir /projects/app")
        #expect(started(viewModel) == "claude \(Self.option) --name agent-tong --add-dir /projects/app")
        #expect(fixture.claudeLaunch.folders.map(\.lastPathComponent) == ["kite", "kite"])
    }

    @Test func withoutASettingsFileTheLineIsAsBefore() async {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startAISession(agent: .claudeCode)
        #expect(started(viewModel) == "claude --name kite")
    }

    @Test(arguments: ["claude --verbose", "claude-wrapper"])
    func codexAndTheCustomCommandAreLeftAlone(custom: String) async {
        fixture.claudeLaunch.setFile(Self.file)
        fixture.settings.set(custom, for: AppSettings.aiSessionCommand)
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startAISession(agent: .custom)
        #expect(started(viewModel) == custom)
        await viewModel.startAISession(agent: .codex)
        #expect(started(viewModel) == "codex")
        #expect(fixture.claudeLaunch.folders.isEmpty)
    }

    @Test(arguments: [
        (TerminalAgentKind.claude, id as String?, "claude \(option) --resume \(id)"),
        (.claude, nil, "claude \(option) --resume"), (.codex, id, "codex resume \(id)"),
    ])
    func resumeRecords(kind: TerminalAgentKind, id: String?, line: String) async throws {
        fixture.claudeLaunch.setFile(Self.file)
        let agent = TerminalAgentResume(kind: kind, sessionID: id)
        fixture.settings.set([TerminalTabsRecord(
            project: fixture.projectRoot, tabs: [TerminalTabRecord(customName: nil, folder: nil, agent: agent)],
            selectedIndex: 0
        )], for: AppSettings.terminalOpenTabs)
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        await viewModel.activate()
        let tab = try #require(viewModel.tabs.first)
        await viewModel.resume(tabID: tab.id)
        #expect(fixture.session(of: tab)?.typedLines == [line])
        viewModel.terminateAll()
    }
}
