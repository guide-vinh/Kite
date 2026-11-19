import AppKit
@testable import TerminalKit
import Testing

/// Brief SEL1, symptom 1 with mouse tracking on (Claude Code's fullscreen renderer turns on 1000/1002/1003/1006): a
/// plain drag goes to the program, as in iTerm2; an Option-drag or a Shift-drag selects in Kite and
/// sends the program nothing. SwiftTerm v1.19.0 only let Shift through; Option-drag was reported to the program.
@MainActor
struct SwiftTermSelectionModifierTests {
    private static let sgrMousePrefix = Array("\u{1B}[<".utf8)

    private func trackingHarness() throws -> SwiftTermSelectionHarness {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        harness.output(ClaudeLikeOutput.mouseTrackingOn)
        return harness
    }

    @Test func optionDragSelectsAndReportsNothing() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.5, 0.5), through: [(2.5, 0.5), (5.0, 0.5)], modifiers: .option)
        #expect(harness.selection == "alpha")
        #expect(harness.sentBytes.isEmpty)
        #expect(harness.view.allowMouseReporting)
    }

    @Test func shiftDragSelectsAndReportsNothing() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.5, 0.5), through: [(2.5, 0.5), (5.0, 0.5)], modifiers: .shift)
        #expect(harness.selection == "alpha")
        #expect(harness.sentBytes.isEmpty)
    }

    /// [design choice, DECISIONS 2026-11-19 SEL1] the program asked for the mouse, so a plain drag is its own.
    @Test func plainDragGoesToTheProgram() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.5, 0.5), through: [(5.0, 0.5)])
        #expect(harness.selection == nil)
        #expect(harness.sentBytes.starts(with: Self.sgrMousePrefix))
    }

    /// After an Option-drag, the next plain press is reported again.
    @Test func reportingResumesAfterAnOptionDrag() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.5, 0.5), through: [(5.0, 0.5)], modifiers: .option)
        try harness.click(column: 1.5, row: 0.5)
        #expect(harness.sentBytes.starts(with: Self.sgrMousePrefix))
    }

    @Test func optionDragWithoutTrackingSelectsAsAPlainDrag() throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 0.5), through: [(5.0, 0.5)], modifiers: .option)
        #expect(harness.selection == "alpha")
    }
}
