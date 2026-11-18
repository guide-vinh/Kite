import CoreKit
import Foundation
@testable import Kite
import Testing

/// New AI Session (`TerminalTabsViewModel+AISession`), over fake sessions and a scripted tool check.
@MainActor
struct TerminalNewAISessionTests {
    private let fixture = TerminalTestFixture()
    /// Claude Code's line in the fixture's project ("kite"), named while Settings say so (step 52, the default).
    private static let namedLine = "claude --name kite"

    private func makeViewModel(command: String? = nil) async -> TerminalTabsViewModel {
        if let command {
            fixture.settings.set(command, for: AppSettings.aiSessionCommand)
        }
        return await fixture.makeActivatedViewModel()
    }

    private func openAISession(in viewModel: TerminalTabsViewModel) async -> FakeTerminalSession? {
        await viewModel.startAISession()
        return fixture.session(of: viewModel.selectedTab)
    }

    /// Nothing is typed: no command, or one New AI Session held and then dropped (UX1-10).
    private func expectNoCommand(_ session: FakeTerminalSession?) {
        #expect(session?.startCount == 1)
        #expect(session?.typesStartupCommand == false)
    }

    // MARK: The command

    @Test func theDefaultCommandIsTypedInTheProjectRoot() async throws {
        let viewModel = await makeViewModel()
        let session = await openAISession(in: viewModel)
        let configuration = try #require(session?.configuration)
        #expect(configuration.startupCommand == Self.namedLine)
        #expect(configuration.workingDirectory == fixture.projectRoot)
        #expect(session?.startCount == 1)
        #expect(viewModel.aiSessionNotice == nil)
    }

    @Test func aChangedSettingsValueReachesTheSession() async {
        let viewModel = await makeViewModel(command: "kite-tool --flag")
        let session = await openAISession(in: viewModel)
        #expect(session?.configuration?.startupCommand == "kite-tool --flag")
        #expect(fixture.aiToolLocator.checkedNames == ["kite-tool"])
    }

    /// Read at each trigger: a value changed after the window opened is used by the next session.
    @Test func theSettingIsReadAtEachTrigger() async {
        let viewModel = await makeViewModel()
        fixture.settings.set("later-tool", for: AppSettings.aiSessionCommand)
        let session = await openAISession(in: viewModel)
        #expect(session?.configuration?.startupCommand == "later-tool")
    }

    @Test(arguments: ["", "   "])
    func anEmptyValueTypesTheDefault(value: String) async {
        let viewModel = await makeViewModel(command: value)
        let session = await openAISession(in: viewModel)
        #expect(session?.configuration?.startupCommand == Self.namedLine)
        #expect(fixture.aiToolLocator.checkedNames == [AISessionCommand.defaultCommand])
    }

    // MARK: Availability

    /// The tab still opens, a plain shell the user can type in, and the panel says why nothing ran.
    @Test func aToolThatIsNotFoundOpensAUsableTabWithoutTheCommandAndShowsTheName() async {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await makeViewModel(command: "missing-tool --flag")
        let before = viewModel.tabs.count
        let session = await openAISession(in: viewModel)
        #expect(viewModel.tabs.count == before + 1)
        expectNoCommand(session)
        #expect(viewModel.aiSessionNotice == .toolNotFound(name: "missing-tool"))
        #expect(fixture.announcer.announcements.count == 1)
        #expect(fixture.announcer.announcements.first?.contains("missing-tool") == true)
    }

    @Test func anUndeterminedToolIsStillTyped() async {
        fixture.aiToolLocator.result = .undetermined
        let viewModel = await makeViewModel()
        let session = await openAISession(in: viewModel)
        #expect(session?.configuration?.startupCommand == Self.namedLine)
        #expect(viewModel.aiSessionNotice == nil)
    }

    /// Shell syntax in the first word: only the shell knows what runs, so the check is skipped and the line typed.
    @Test func aFirstWordWithShellSyntaxIsNotCheckedAndIsTyped() async {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await makeViewModel(command: "SOME_VAR=1 tool")
        let session = await openAISession(in: viewModel)
        #expect(fixture.aiToolLocator.checkedNames.isEmpty)
        #expect(session?.configuration?.startupCommand == "SOME_VAR=1 tool")
    }

    // MARK: An invalid value

    @Test func anInvalidValueShowsTheErrorAndOpensNoTab() async {
        let viewModel = await makeViewModel(command: "tool\nrm")
        let before = viewModel.tabs.count
        var shownPanel = 0
        viewModel.onUserOpenedTab = { shownPanel += 1 }
        await viewModel.startAISession()
        #expect(viewModel.tabs.count == before)
        guard case let .invalidCommand(message) = viewModel.aiSessionNotice else {
            Issue.record("expected the invalid-command notice")
            return
        }
        #expect(message == AISessionCommandError.containsControlCharacter.errorDescription)
        #expect(fixture.announcer.announcements == [message])
        #expect(fixture.aiToolLocator.checkedNames.isEmpty)
        #expect(shownPanel == 1) // A hidden panel comes up to show why nothing opened.
    }

    // MARK: Guards

    @Test func whileTheEnvironmentIsLoadingNothingHappens() async {
        let fixture = TerminalTestFixture(suspendsUntilReleased: true)
        let viewModel = fixture.makeViewModel()
        #expect(!viewModel.canCreateTab)
        await viewModel.startAISession()
        #expect(viewModel.tabs.isEmpty)
        #expect(fixture.aiToolLocator.checkedNames.isEmpty)
        #expect(viewModel.aiSessionNotice == nil)
    }

    /// While git runs there is no room: nothing opens now, and the trigger waits for git as ⌘T does (review B-m4).
    @Test func noRoomForTheTabWaitsAndOpensAfterwards() async {
        let viewModel = await makeViewModel()
        let before = viewModel.tabs.count
        viewModel.makeRoomForUserTab = { false }
        var deferred: [@MainActor () -> Void] = []
        viewModel.deferUserTab = { deferred.append($0) }
        var opened = 0
        viewModel.onUserOpenedTab = { opened += 1 }
        await viewModel.startAISession()
        #expect(viewModel.tabs.count == before)
        #expect(opened == 0)
        #expect(deferred.count == 1, "handed to the queue that runs when git ends")
        viewModel.makeRoomForUserTab = { true }
        deferred.forEach { $0() }
        #expect(await Poll.until { viewModel.tabs.count == before + 1 })
        #expect(opened == 1)
    }

    @Test func aTabOpenedByTheActionTellsTheWorkspace() async {
        let viewModel = await makeViewModel()
        var opened = 0
        viewModel.onUserOpenedTab = { opened += 1 }
        await viewModel.startAISession()
        #expect(opened == 1)
    }

    /// The window closes during the check: no tab opens when the answer arrives.
    @Test func theWorkspaceClosedDuringTheCheckOpensNoTab() async {
        let viewModel = await makeViewModel()
        fixture.aiToolLocator.hold()
        let task = Task { await viewModel.startAISession() }
        #expect(await waitUntil { fixture.aiToolLocator.checkedNames.count == 1 })
        viewModel.terminateAll()
        fixture.aiToolLocator.release()
        await task.value
        #expect(viewModel.tabs.isEmpty)
        #expect(viewModel.selectedTabID == nil)
    }

    /// UX1-10: the check no longer blocks New AI Session; each trigger opens its own tab at once.
    @Test func aSecondTriggerDuringTheCheckOpensItsOwnTab() async {
        let viewModel = await makeViewModel()
        let before = viewModel.tabs.count
        fixture.aiToolLocator.hold()
        let first = Task { await viewModel.startAISession() }
        #expect(await waitUntil { fixture.aiToolLocator.checkedNames.count == 1 })
        viewModel.newAISession()
        #expect(await waitUntil { fixture.aiToolLocator.checkedNames.count == 2 })
        #expect(viewModel.tabs.count == before + 2)
        fixture.aiToolLocator.release()
        await first.value
        #expect(await waitUntil { !viewModel.isCheckingAITool })
        #expect(viewModel.tabs.count == before + 2)
    }

    // MARK: Restart

    /// The exit bar's Restart starts a plain shell: the command is one-shot.
    @Test func restartingTheTabStartsAPlainShell() async throws {
        let viewModel = await makeViewModel()
        let session = await openAISession(in: viewModel)
        let tab = try #require(viewModel.selectedTab)
        session?.simulateExit(.exited(0))
        viewModel.restart(id: tab.id)
        let restarted = try #require(fixture.sessionProvider.sessions.last)
        #expect(restarted !== session)
        #expect(restarted.configuration?.startupCommand == nil)
    }

    // MARK: Notice

    @Test func theNoticeIsDismissedAndClearedByTheNextAttempt() async {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        #expect(viewModel.aiSessionNotice != nil)
        viewModel.dismissAISessionNotice()
        #expect(viewModel.aiSessionNotice == nil)
        await viewModel.startAISession()
        #expect(viewModel.aiSessionNotice != nil)
        fixture.aiToolLocator.result = .found
        await viewModel.startAISession()
        #expect(viewModel.aiSessionNotice == nil)
    }

    /// A plain New Tab types nothing (the command is New AI Session's alone).
    @Test func aPlainNewTabHasNoStartupCommand() async {
        let viewModel = await makeViewModel()
        viewModel.newTab()
        expectNoCommand(fixture.session(of: viewModel.selectedTab))
    }
}
