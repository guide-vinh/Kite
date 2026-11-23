import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 follow-up f1: Settings → General → AI Session shows the Custom command field only while Custom is the
/// default agent (with Codex or Claude Code it showed "claude", which neither runs). The stored command is kept while
/// the field is hidden. Checked on the view model and in the hosted pane, where choosing Custom shows the field (and
/// another agent hides it) within the interaction budget.
@MainActor
struct GeneralSettingsCustomCommandTests {
    private static let storedCommand = "kite-agent --resume"
    private static let fieldLabel = "Custom command"
    private static let size = NSSize(width: Layout.settingsWindowWidth.base, height: 1600)
    /// The interaction pass: a visible result within about 100 ms of the choice.
    private static let clickBudget: Duration = .milliseconds(100)

    @Test(arguments: [(AIAgentChoice.claudeCode, false), (.codex, false), (.custom, true)])
    func theFieldShowsOnlyForCustom(agent: AIAgentChoice, shows: Bool) {
        let store = FakeSettingsStore()
        store.set(Self.storedCommand, for: AppSettings.aiSessionCommand)
        store.set(agent, for: AppSettings.aiDefaultAgent)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.showsCustomCommand == shows)
        #expect(viewModel.aiSessionCommand == Self.storedCommand, "the field's text is the stored command")
    }

    @Test func switchingAwayFromCustomKeepsTheStoredCommand() {
        let store = FakeSettingsStore()
        store.set(Self.storedCommand, for: AppSettings.aiSessionCommand)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.showsCustomCommand, "a command stored before step 50 shows Custom")
        viewModel.defaultAgent = .codex
        #expect(!viewModel.showsCustomCommand)
        #expect(store.value(for: AppSettings.aiSessionCommand) == Self.storedCommand)
        viewModel.defaultAgent = .custom
        #expect(viewModel.showsCustomCommand)
        #expect(viewModel.aiSessionCommand == Self.storedCommand)
    }

    // MARK: Hosted pane

    private func host(_ viewModel: GeneralSettingsViewModel) -> NSWindow {
        let window = HostingWindowFactory.makeWindow(
            with: GeneralSettingsView(viewModel: viewModel)
                .environment(\.palette, Palette(theme: .kiteSky))
                .environment(\.locale, Locale(identifier: "en")),
            size: Self.size, appearance: .aqua, appearsKey: true
        )
        window.makeKeyAndOrderFront(nil)
        return window
    }

    /// The command fields the pane shows (the AI Session field is the only one labelled "Custom command").
    private func commandFields(in window: NSWindow) -> [SettingsNativeTextField] {
        window.layoutIfNeeded()
        return FirstClickProbe.views(of: SettingsNativeTextField.self, under: window.contentView)
            .filter { $0.accessibilityLabel() == Self.fieldLabel && $0.window != nil && !$0.isHiddenOrHasHiddenAncestor
            }
    }

    @Test(arguments: [AIAgentChoice.claudeCode, .codex, .custom])
    func theHostedPaneShowsTheFieldOnlyForCustom(agent: AIAgentChoice) async throws {
        let store = FakeSettingsStore()
        store.set(Self.storedCommand, for: AppSettings.aiSessionCommand)
        store.set(agent, for: AppSettings.aiDefaultAgent)
        let window = host(GeneralSettingsViewModel(store: store))
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let fields = commandFields(in: window)
        #expect(fields.count == (agent == .custom ? 1 : 0), "\(agent): \(fields.count) command field(s)")
        #expect(fields.allSatisfy { $0.stringValue == Self.storedCommand })
    }

    /// Choosing Custom shows the field in the hosted pane within the interaction budget, with the stored command;
    /// choosing Claude Code hides it within the budget and keeps the command. The choice is set on the view model, as
    /// the segmented control's item does on a click: a real click on that SwiftUI item cannot be driven here (the test
    /// app is never active, the view under the item does not take the activating click, and a press sent to the
    /// window did not reach the gesture either), so the click itself is left to the live check.
    @Test(.tags(.timingBudget), .runsTimingBudget)
    func choosingCustomShowsTheFieldAtOnceAndAnotherAgentHidesIt() async throws {
        let store = FakeSettingsStore()
        store.set(Self.storedCommand, for: AppSettings.aiSessionCommand)
        store.set(.codex, for: AppSettings.aiDefaultAgent)
        let viewModel = GeneralSettingsViewModel(store: store)
        let window = host(viewModel)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(commandFields(in: window).isEmpty)
        let clock = ContinuousClock()

        var start = clock.now
        viewModel.defaultAgent = .custom
        #expect(await Poll.until(timeout: .seconds(1)) { commandFields(in: window).count == 1 }, "the field shows")
        let shown = clock.now - start
        #expect(shown <= Self.clickBudget, "the field showed after \(shown)")
        #expect(commandFields(in: window).first?.stringValue == Self.storedCommand)

        start = clock.now
        viewModel.defaultAgent = .claudeCode
        #expect(await Poll.until(timeout: .seconds(1)) { commandFields(in: window).isEmpty }, "the field hides")
        let hidden = clock.now - start
        #expect(hidden <= Self.clickBudget, "the field hid after \(hidden)")
        #expect(store.value(for: AppSettings.aiSessionCommand) == Self.storedCommand)
        print("[f1] field shown after \(shown), hidden after \(hidden)") // Evidence for the report.
    }
}
