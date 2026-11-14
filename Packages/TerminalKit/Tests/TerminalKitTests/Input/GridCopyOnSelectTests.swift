import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Copy on select on the own terminal (FR-TERM-30), with real mouse events on the view and its private pasteboard:
/// with the setting on, the end of a drag, a double click and a triple click copy exactly what Copy copies; a plain
/// click and keyboard Select All do not; with it off nothing is copied.
@MainActor
struct GridCopyOnSelectTests {
    private static let kept = "kept"

    private func harness(copiesOnSelect: Bool) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.inputBehavior = { TerminalInputBehavior(copiesOnSelect: copiesOnSelect) }
        harness.feed("alpha beta gamma\r\nsecond line")
        harness.pasteboard.clearContents()
        harness.pasteboard.setString(Self.kept, forType: .string)
        return harness
    }

    /// What Copy (⌘C) puts on the pasteboard for the current selection.
    private func copyText(_ harness: GridMouseHarness) -> String? {
        let selection = harness.view.selection
        return selection.map { harness.view.copiedText(of: $0) }
    }

    @Test func dragCopiesWhenOn() throws {
        let harness = try harness(copiesOnSelect: true)
        try harness.drag(from: (0, 0.5), through: [(3, 0.5), (5, 0.5)])
        #expect(harness.pasteboard.string(forType: .string) == "alpha")
        #expect(harness.pasteboard.string(forType: .string) == copyText(harness))
        #expect(harness.pasteboard.types == PlainStringPasteboard.types)
    }

    @Test func doubleAndTripleClickCopyWhenOn() throws {
        let harness = try harness(copiesOnSelect: true)
        try harness.click(column: 7.5, row: 0.5, clickCount: 2)
        #expect(harness.pasteboard.string(forType: .string) == "beta")
        try harness.click(column: 7.5, row: 0.5, clickCount: 3)
        #expect(harness.pasteboard.string(forType: .string) == copyText(harness))
        #expect(harness.pasteboard.string(forType: .string)?.hasPrefix("alpha beta gamma") == true)
    }

    @Test func shiftClickExtensionCopiesWhenOn() throws {
        let harness = try harness(copiesOnSelect: true)
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)])
        try harness.click(column: 10, row: 0.5, modifiers: .shift)
        #expect(harness.pasteboard.string(forType: .string) == "alpha beta")
    }

    @Test func plainClickDoesNotCopy() throws {
        let harness = try harness(copiesOnSelect: true)
        try harness.click(column: 2.5, row: 0.5)
        #expect(harness.pasteboard.string(forType: .string) == Self.kept)
    }

    @Test func nothingIsCopiedWhenOff() throws {
        let harness = try harness(copiesOnSelect: false)
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)])
        try harness.click(column: 7.5, row: 0.5, clickCount: 2)
        try harness.click(column: 7.5, row: 0.5, clickCount: 3)
        #expect(harness.view.hasSelection)
        #expect(harness.pasteboard.string(forType: .string) == Self.kept)
    }

    @Test(arguments: [true, false])
    func selectAllFromTheKeyboardDoesNotCopy(setting: Bool) throws {
        let harness = try harness(copiesOnSelect: setting)
        harness.view.selectAll(nil)
        #expect(harness.view.hasSelection)
        #expect(harness.pasteboard.string(forType: .string) == Self.kept)
    }

    /// The view reads the behaviour at each selection: a Settings change reaches an open tab.
    @Test func switchChangeAppliesToTheOpenView() throws {
        let setting = InputBehaviorSwitch()
        let harness = try harness(copiesOnSelect: false)
        harness.view.inputBehavior = setting.read
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)])
        #expect(harness.pasteboard.string(forType: .string) == Self.kept)
        setting.value.copiesOnSelect = true
        try harness.drag(from: (6, 0.5), through: [(10, 0.5)])
        #expect(harness.pasteboard.string(forType: .string) == "beta")
    }
}
