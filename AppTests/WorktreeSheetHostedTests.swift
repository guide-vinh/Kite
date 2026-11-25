import AppKit
@testable import Kite
import SwiftUI
import Testing

/// G5, the name sheet in a real project window (`WorktreeSheetHost`, fakes only): the field has the keyboard and its
/// whole text is selected when the sheet opens, Esc closes it and gives the keyboard back to the terminal, Return
/// creates, a click on Create or Cancel (found in the accessibility tree, as an assistive app finds them) is not eaten,
/// both answer the accessibility press, the new project's AI tab starting in another window steals no
/// focus, and the latency from a click on Create to the sheet's progress state (timing budget).
@MainActor
@Suite(.serialized)
struct WorktreeSheetHostedTests {
    /// A click on Create until the sheet shows its progress row: one SwiftUI button action and one state change.
    /// Measured locally at about 20 to 60 ms; the budget leaves room for a loaded runner.
    private static let clickToProgressBudget: TimeInterval = 0.3

    private static let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
    private static let enter = Shortcut(key: KeyEquivalent.return.character, modifiers: [])

    @Test func theFieldHasTheKeyboardWithItsTextSelectedAndEscGivesItBack() async throws {
        let host = try await WorktreeSheetHost.make()
        let sheet = try await host.openSheet()
        #expect(await Poll.until { host.focusedField(in: sheet) != nil }, "the name field has the keyboard")
        let editor = try #require(sheet.firstResponder as? NSTextView)
        #expect(editor.string == "ai-session-1")
        #expect(editor.selectedRange() == NSRange(location: 0, length: editor.string.utf16.count), "all selected")
        try await host.press(Self.escape, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "Esc closed the sheet")
        #expect(host.actions.launcher.prompt == nil)
        #expect(await Poll.until { host.window.firstResponder === host.terminal }, "back to the terminal")
        #expect(await host.service.adds.isEmpty, "nothing was made")
        await host.close()
    }

    @Test func returnCreatesAndTheNewTabInAnotherWindowStealsNoFocus() async throws {
        let host = try await WorktreeSheetHost.make()
        let sheet = try await host.openSheet()
        #expect(await Poll.until { host.focusedField(in: sheet) != nil })
        try await host.press(Self.enter, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "Return created and closed the sheet")
        #expect(await host.service.adds.map(\.branch) == ["ai-session-1"])
        #expect(await Poll.until { host.window.firstResponder === host.terminal }, "harbor's terminal again")
        let lantern = try host.openLantern()
        #expect(await Poll.until {
            host.fixture.workspace(WorktreeSheetHost.lantern)?.terminal.tabs.contains {
                ($0.session as? FakeTerminalSession)?.configuration?.startupCommand != nil
            } == true
        }, "lantern's AI tab started")
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(host.window.firstResponder === host.terminal, "no focus steal in harbor's window")
        await host.close([lantern])
    }

    @Test func aClickOnCancelIsNotEaten() async throws {
        let host = try await WorktreeSheetHost.make()
        let sheet = try await host.openSheet()
        let cancel = try #require(await host.button(WorktreeSheetText.cancel(), in: sheet), "Cancel is exposed")
        let point = host.centre(of: cancel, in: sheet)
        #expect(try FirstClickProbe.takesFirstClick(at: point, in: sheet), "the sheet takes the first click")
        try FirstClickProbe.click(at: point, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "one click on Cancel closed the sheet")
        #expect(await Poll.until { host.window.firstResponder === host.terminal })
        await host.close()
    }

    @Test func bothButtonsAreExposedAndAnswerTheAccessibilityPress() async throws {
        let host = try await WorktreeSheetHost.make()
        let sheet = try await host.openSheet()
        #expect(await host.button(WorktreeSheetText.cancel(), in: sheet) != nil, "Cancel is exposed")
        let create = try #require(await host.button(WorktreeSheetText.create(), in: sheet), "Create is exposed")
        host.pressAccessibly(create)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "the press on Create closed the sheet")
        #expect(await host.service.adds.map(\.branch) == ["ai-session-1"])
        let again = try await host.openSheet()
        let cancel = try #require(await host.button(WorktreeSheetText.cancel(), in: again))
        host.pressAccessibly(cancel)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "the press on Cancel closed the sheet")
        #expect(await host.service.adds.count == 1, "Cancel made nothing")
        await host.close()
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aClickOnCreateShowsProgressWithinTheBudget() async throws {
        let host = try await WorktreeSheetHost.make()
        await host.service.holdAdds()
        let sheet = try await host.openSheet()
        let button = try #require(await host.button(WorktreeSheetText.create(), in: sheet), "Create is exposed")
        let create = host.centre(of: button, in: sheet)
        let prompt = try #require(host.actions.launcher.prompt)
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: create, in: sheet)
        let shown = await Poll.until(timeout: .seconds(2)) {
            prompt.isCreating && host.showsProgress(in: sheet)
        }
        let seconds = ProcessInfo.processInfo.systemUptime - start
        print("[WorktreeSheetHostedTests] click to progress: \(Int(seconds * 1000)) ms") // The report's number.
        #expect(shown, "one click on Create started git and showed the progress row")
        #expect(seconds < Self.clickToProgressBudget, "click to progress: \(Int(seconds * 1000)) ms")
        #expect(!prompt.canCreate, "Create is disabled while git works")
        try FirstClickProbe.click(at: create, in: sheet)
        await host.service.openGate()
        #expect(await Poll.until { host.window.attachedSheet == nil })
        #expect(await host.service.adds.count == 1, "the second click did nothing")
        await host.close()
    }
}
