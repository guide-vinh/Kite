import CoreKit
import Foundation
@testable import Kite
import Observation
import Testing

/// Brief 41 B3: New AI Session's busy state. From the trigger until the tool check answers, the view model says which
/// tool it is checking (`aiToolBeingChecked`, observable), the button and the menu item are disabled
/// (`canStartAISession`, `TerminalCommands.isNewAISessionEnabled`), and a second trigger does nothing; afterwards the
/// state is clear on every path. The tooltip and VoiceOver text exist in English and Vietnamese.
@MainActor
struct NewAISessionBusyTests {
    /// Main-actor turns given to the second triggers to reach the check, if they wrongly would.
    private static let yields = 10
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
        let task = Task { await viewModel.startAISession() }
        #expect(await waitUntil { fixture.aiToolLocator.checkedNames.count == 1 })
        return task
    }

    private func expectBusy(_ viewModel: TerminalTabsViewModel, checking name: String) {
        #expect(viewModel.aiToolBeingChecked == name)
        #expect(viewModel.isCheckingAITool)
        #expect(!viewModel.canStartAISession)
        #expect(viewModel.canCreateTab, "only New AI Session is busy; New Tab stays enabled")
        #expect(!TerminalCommands.isNewAISessionEnabled(viewModel))
    }

    private func expectIdle(_ viewModel: TerminalTabsViewModel) {
        #expect(viewModel.aiToolBeingChecked == nil)
        #expect(!viewModel.isCheckingAITool)
    }

    @Test(arguments: [AIToolAvailability.found, .notFound, .undetermined])
    func busyWhileTheCheckRunsAndClearAfterItsAnswer(answer: AIToolAvailability) async {
        fixture.aiToolLocator.result = answer
        let viewModel = await makeViewModel(command: "kite-tool --flag")
        let before = viewModel.tabs.count
        #expect(viewModel.canStartAISession)
        let task = await startHeld(in: viewModel)
        expectBusy(viewModel, checking: "kite-tool")
        #expect(viewModel.tabs.count == before, "no tab opens before the answer")
        fixture.aiToolLocator.release()
        await task.value
        expectIdle(viewModel)
        #expect(viewModel.canStartAISession)
        #expect(TerminalCommands.isNewAISessionEnabled(viewModel))
        #expect(viewModel.tabs.count == before + 1)
        #expect((viewModel.aiSessionNotice != nil) == (answer == .notFound))
    }

    /// Observers (the button, the menu) are told when the check starts and when it ends.
    @Test func theBusyStateIsObservable() async {
        let viewModel = await makeViewModel()
        let started = ObservationFlag()
        withObservationTracking { _ = viewModel.canStartAISession } onChange: { started.set() }
        let task = await startHeld(in: viewModel)
        #expect(started.isSet)
        let ended = ObservationFlag()
        withObservationTracking { _ = viewModel.canStartAISession } onChange: { ended.set() }
        fixture.aiToolLocator.release()
        await task.value
        #expect(ended.isSet)
    }

    @Test func aSecondTriggerWhileBusyOpensNoTabAndNoSecondCheck() async {
        let viewModel = await makeViewModel()
        let before = viewModel.tabs.count
        let task = await startHeld(in: viewModel)
        // Not awaited before the release: a second check would wait on the held locator (the test would hang).
        let second = Task { await viewModel.startAISession() }
        viewModel.newAISession()
        for _ in 0 ..< Self.yields {
            await Task.yield()
        }
        #expect(viewModel.tabs.count == before)
        #expect(fixture.aiToolLocator.checkedNames.count == 1)
        fixture.aiToolLocator.release()
        await task.value
        await second.value
        #expect(fixture.aiToolLocator.checkedNames.count == 1)
        #expect(viewModel.tabs.count == before + 1)
    }

    @Test func anInvalidSettingIsNeverBusy() async {
        let viewModel = await makeViewModel(command: "tool\nrm")
        await viewModel.startAISession()
        expectIdle(viewModel)
        #expect(viewModel.canStartAISession)
        #expect(fixture.aiToolLocator.checkedNames.isEmpty)
    }

    /// The window's tabs end during the check (the window closes): the answer opens nothing and clears the state.
    @Test func endingTheTabsDuringTheCheckClearsTheBusyState() async {
        let viewModel = await makeViewModel()
        let task = await startHeld(in: viewModel)
        viewModel.terminateAll()
        fixture.aiToolLocator.release()
        await task.value
        expectIdle(viewModel)
        #expect(viewModel.tabs.isEmpty)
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
