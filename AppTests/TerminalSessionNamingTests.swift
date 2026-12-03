import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 52: New AI Session names Claude Code sessions after the project folder (`claude --name kite`, the fixture's
/// folder), numbers a name a live tab already has, and never names Codex, Custom or a session while the setting is off.
@MainActor
struct TerminalSessionNamingTests {
    private let fixture = TerminalTestFixture()

    private func makeViewModel() async -> TerminalTabsViewModel {
        await fixture.makeActivatedViewModel()
    }

    private func start(_ agent: AIAgentChoice? = nil, in viewModel: TerminalTabsViewModel) async -> String? {
        await viewModel.startAISession(agent: agent)
        return fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand
    }

    @Test func claudeCodeIsNamedAfterTheProjectFolderAndTheTabIsTagged() async {
        let viewModel = await makeViewModel()
        #expect(await start(in: viewModel) == "claude --name kite")
        #expect(viewModel.selectedTab?.claudeSessionName == "kite")
        #expect(fixture.aiToolLocator.checkedNames == ["claude"], "the tool check still asks for claude")
    }

    @Test func theSecondAndThirdTabsGetNumbers() async {
        let viewModel = await makeViewModel()
        _ = await start(.claudeCode, in: viewModel)
        #expect(await start(.claudeCode, in: viewModel) == "claude --name kite-2")
        #expect(await start(.claudeCode, in: viewModel) == "claude --name kite-3")
    }

    @Test func aClosedTabFreesItsNameForTheNext() async throws {
        let viewModel = await makeViewModel()
        _ = await start(.claudeCode, in: viewModel)
        _ = await start(.claudeCode, in: viewModel)
        let second = try #require(viewModel.tabs.first { $0.claudeSessionName == "kite-2" })
        _ = await start(.claudeCode, in: viewModel)
        viewModel.closeTab(id: second.id)
        #expect(await start(.claudeCode, in: viewModel) == "claude --name kite-2")
        #expect(viewModel.liveClaudeSessionNames == ["kite", "kite-2", "kite-3"])
    }

    @Test func plainTabsAreNotTagged() async {
        let viewModel = await makeViewModel()
        viewModel.openTab(workingDirectory: nil)
        #expect(viewModel.tabs.allSatisfy { $0.claudeSessionName == nil })
    }

    @Test func turnedOffInSettingsClaudeCodeStartsPlain() async {
        fixture.settings.set(false, for: AppSettings.aiNamesClaudeSessions)
        let viewModel = await makeViewModel()
        #expect(await start(.claudeCode, in: viewModel) == "claude")
        #expect(viewModel.selectedTab?.claudeSessionName == nil)
    }

    @Test func codexIsNeverNamed() async {
        let viewModel = await makeViewModel()
        #expect(await start(.codex, in: viewModel) == "codex")
        #expect(viewModel.selectedTab?.claudeSessionName == nil)
    }

    /// Custom types the user's own command, even when it is `claude` with options.
    @Test func aCustomClaudeCommandIsNotNamed() async {
        fixture.settings.set("claude --verbose", for: AppSettings.aiSessionCommand)
        let viewModel = await makeViewModel()
        #expect(await start(.custom, in: viewModel) == "claude --verbose")
        #expect(viewModel.selectedTab?.claudeSessionName == nil)
    }

    /// Review 52 #3: a tab whose tool was not found runs nothing under the name, so it neither keeps the tag nor takes
    /// the name from the next tab.
    @Test func aToolNotFoundLeavesTheTabUntaggedAndTheNameFree() async {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await makeViewModel()
        _ = await start(.claudeCode, in: viewModel)
        #expect(viewModel.selectedTab?.claudeSessionName == nil)
        fixture.aiToolLocator.result = .found
        #expect(await start(.claudeCode, in: viewModel) == "claude --name kite")
    }

    /// HUBV2: Start Supervisor passes `projects.md`'s session name; Claude Code starts under it as is, also while the
    /// setting is off (the Coordinator messages it by that name). Codex is still never named.
    @Test func aGivenSessionNameIsUsedAsIs() async {
        fixture.settings.set(false, for: AppSettings.aiNamesClaudeSessions)
        let viewModel = await makeViewModel()
        await viewModel.startAISession(agent: .claudeCode, sessionName: "harbor sup")
        let line = fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand
        #expect(line == "claude --name 'harbor sup'")
        #expect(viewModel.selectedTab?.claudeSessionName == "harbor sup")
        await viewModel.startAISession(agent: .codex, sessionName: "harbor sup")
        #expect(fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand == "codex")
    }

    /// A given name that cannot be typed (a backslash) falls back to the folder's rule.
    @Test func aGivenNameThatCannotBeTypedFallsBackToTheFolderName() async {
        let viewModel = await makeViewModel()
        await viewModel.startAISession(agent: .claudeCode, sessionName: "bad\\name")
        #expect(fixture.session(of: viewModel.selectedTab)?.configuration?.startupCommand == "claude --name kite")
    }

    @Test func theNamingSettingDefaultsToOn() {
        #expect(AppSettings.aiNamesClaudeSessions.defaultValue)
    }

    /// HUB-C: another open project's folder is also named `kite`, so this one's sessions carry the parent folder.
    @Test func aFolderNameSharedWithAnotherOpenProjectGetsItsParent() async {
        await fixture.loader.load()
        let other = URL(filePath: "/elsewhere/kite", directoryHint: .isDirectory)
        let viewModel = fixture.makeViewModel(openProjects: [fixture.projectRoot, other])
        await viewModel.activate()
        #expect(await start(.claudeCode, in: viewModel) == "claude --name kite@projects")
        #expect(await start(.claudeCode, in: viewModel) == "claude --name kite@projects-2")
    }
}
