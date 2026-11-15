import CoreKit
import Foundation
@testable import Kite
import Observation
import Testing

/// New AI Session while its tool check runs (brief 41 B3, changed by UX1-10). The tab opens at once, with its command
/// held; the view model says which tool it is checking (`aiToolBeingChecked`, observable, the button's help text); the
/// button and the menu item stay enabled, and a second trigger opens a second tab at once. Afterwards the state is
/// clear on every path. The checking text exists in English and Vietnamese.
@MainActor
struct NewAISessionBusyTests {
    private let fixture = TerminalTestFixture()

    private func makeViewModel(command: String? = nil) async -> TerminalTabsViewModel {
        if let command {
            fixture.settings.set(command, for: AppSettings.aiSessionCommand)
        }
        return await fixture.makeActivatedViewModel()
    }

    /// Starts New AI Session with the check held, waits until the check is asked, and returns the running trigger.
    private func startHeld(in viewModel: TerminalTabsViewModel) async -> Task<Void, Never> {
        fixture.aiToolLocator.hold()
        let count = fixture.aiToolLocator.checkedNames.count
        let task = Task { await viewModel.startAISession() }
        #expect(await waitUntil { fixture.aiToolLocator.checkedNames.count == count + 1 })
        return task
    }

    private func expectIdle(_ viewModel: TerminalTabsViewModel) {
        #expect(viewModel.aiToolBeingChecked == nil)
        #expect(!viewModel.isCheckingAITool)
    }

    /// Failed before UX1-10: no tab opened until the check answered.
    @Test(arguments: [AIToolAvailability.found, .notFound, .undetermined])
    func theTabIsOpenDuringTheCheckAndTheAnswerDecidesTheTyping(answer: AIToolAvailability) async throws {
        fixture.aiToolLocator.result = answer
        let viewModel = await makeViewModel(command: "kite-tool --flag")
        let before = viewModel.tabs.count
        let task = await startHeld(in: viewModel)
        #expect(viewModel.tabs.count == before + 1, "the tab is there before the answer")
        let session = try #require(fixture.session(of: viewModel.selectedTab))
        #expect(session.startCount == 1)
        #expect(session.isStartupCommandHeld, "nothing is typed while the check runs")
        #expect(viewModel.aiToolBeingChecked == "kite-tool")
        #expect(viewModel.canStartAISession, "the check does not disable the button")
        #expect(TerminalCommands.isNewAISessionEnabled(viewModel))
        #expect(viewModel.aiSessionNotice == nil)
        fixture.aiToolLocator.release()
        await task.value
        expectIdle(viewModel)
        #expect(viewModel.tabs.count == before + 1)
        #expect(session.startupCommandReleases == [answer != .notFound])
        #expect(session.typesStartupCommand == (answer != .notFound))
        #expect((viewModel.aiSessionNotice != nil) == (answer == .notFound))
    }

    /// Observers (the button's help text) are told when the check starts and when it ends.
    @Test func theCheckingStateIsObservable() async {
        let viewModel = await makeViewModel()
        let started = ObservationFlag()
        withObservationTracking { _ = viewModel.aiToolBeingChecked } onChange: { started.set() }
        let task = await startHeld(in: viewModel)
        #expect(started.isSet)
        let ended = ObservationFlag()
        withObservationTracking { _ = viewModel.aiToolBeingChecked } onChange: { ended.set() }
        fixture.aiToolLocator.release()
        await task.value
        #expect(ended.isSet)
    }

    /// One click, one tab, at once: a second trigger during the check is not eaten.
    @Test func aSecondTriggerDuringTheCheckOpensASecondTabAtOnce() async {
        let viewModel = await makeViewModel()
        let before = viewModel.tabs.count
        let first = await startHeld(in: viewModel)
        let second = await startHeld(in: viewModel)
        #expect(viewModel.tabs.count == before + 2)
        fixture.aiToolLocator.release()
        await first.value
        await second.value
        expectIdle(viewModel)
        #expect(viewModel.tabs.count == before + 2)
    }

    /// Review B-m3: the first check to end does not clear the state while the second still runs.
    @Test func theStateLastsUntilTheLastCheckEnds() async {
        let viewModel = await makeViewModel(command: "kite-tool")
        let first = await startHeld(in: viewModel)
        let second = await startHeld(in: viewModel)
        fixture.aiToolLocator.releaseFirst()
        await first.value
        #expect(viewModel.isCheckingAITool, "the second check still runs")
        #expect(viewModel.aiToolBeingChecked == "kite-tool")
        fixture.aiToolLocator.release()
        await second.value
        expectIdle(viewModel)
    }

    /// Review B-m3: the AI tab closed during the check: nothing is typed, and no notice explains a tab that is gone.
    @Test func closingTheTabDuringTheCheckShowsNoNotice() async throws {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await makeViewModel()
        let task = await startHeld(in: viewModel)
        let tab = try #require(viewModel.selectedTab)
        viewModel.closeTab(id: tab.id)
        fixture.aiToolLocator.release()
        await task.value
        expectIdle(viewModel)
        #expect(!viewModel.tabs.contains { $0.id == tab.id })
        #expect(viewModel.aiSessionNotice == nil)
    }

    @Test func anInvalidSettingIsNeverBusy() async {
        let viewModel = await makeViewModel(command: "tool\nrm")
        await viewModel.startAISession()
        expectIdle(viewModel)
        #expect(viewModel.canStartAISession)
        #expect(fixture.aiToolLocator.checkedNames.isEmpty)
    }

    /// The window's tabs end during the check (the window closes): the answer types nothing, shows no notice and clears
    /// the state.
    @Test func endingTheTabsDuringTheCheckClearsTheState() async throws {
        fixture.aiToolLocator.result = .notFound
        let viewModel = await makeViewModel()
        let task = await startHeld(in: viewModel)
        let session = try #require(fixture.session(of: viewModel.selectedTab))
        viewModel.terminateAll()
        fixture.aiToolLocator.release()
        await task.value
        expectIdle(viewModel)
        #expect(viewModel.tabs.isEmpty)
        #expect(session.terminateCount == 1)
        #expect(viewModel.aiSessionNotice == nil)
    }

    @Test func theMenuItemNeedsAProjectWindow() {
        #expect(!TerminalCommands.isNewAISessionEnabled(nil))
    }

    @Test(arguments: [("en", "Checking for “kite-tool”…"), ("vi", "Đang kiểm tra “kite-tool”…")])
    func theCheckingTextIsLocalized(language: String, expected: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        #expect(NewAISessionHelpText.checking(toolName: "kite-tool", bundle: bundle, locale: locale) == expected)
        let raw = bundle.localizedString(forKey: "terminal.newAISession.checking", value: nil, table: "Terminal")
        #expect(raw != "terminal.newAISession.checking", "\(language) has the key")
    }
}

/// Set once by an observation's `onChange`, which may run off the main actor.
private final class ObservationFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool {
        lock.withLock { value }
    }

    func set() {
        lock.withLock { value = true }
    }
}
