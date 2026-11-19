import AppKit
@testable import TerminalKit
import Testing

/// Brief KE-A, with mouse tracking on (Claude Code's fullscreen renderer): a plain drag goes to the program; Option
/// or Shift selects and sends nothing (iTerm2's rule, SEL1). [design choice] Under tracking Option-drag is linear,
/// since the Option is used for the bypass; without tracking it stays rectangular (T11).
@MainActor
struct GridSelectionModifierTests {
    private static let sgrMousePrefix = Array("\u{1B}[<".utf8)

    private func trackingHarness() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        harness.feed(ClaudeLikeOutput.mouseTrackingOn)
        harness.clearBytes()
        return harness
    }

    @Test func optionDragSelectsAndReportsNothing() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.2, 0.5), through: [(2.5, 0.5), (5.0, 0.5)], modifiers: .option)
        #expect(harness.copiedText() == "alpha")
        #expect(harness.bytes.isEmpty)
    }

    @Test func optionDragUnderTrackingIsLinear() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (6.0, 0.5), through: [(6.0, 1.5)], modifiers: .option)
        #expect(harness.view.selection?.isRectangular == false)
        #expect(harness.copiedText() == "beta gamma\nsecond")
    }

    @Test func shiftDragSelectsAndReportsNothing() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.2, 0.5), through: [(2.5, 0.5), (5.0, 0.5)], modifiers: .shift)
        #expect(harness.copiedText() == "alpha")
        #expect(harness.bytes.isEmpty)
    }

    @Test func plainDragGoesToTheProgram() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        #expect(harness.view.selection == nil)
        #expect(harness.bytes.starts(with: Self.sgrMousePrefix))
    }

    @Test func reportingResumesAfterAnOptionDrag() throws {
        let harness = try trackingHarness()
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)], modifiers: .option)
        harness.clearBytes()
        try harness.click(column: 1.5, row: 0.5)
        #expect(harness.bytes.starts(with: Self.sgrMousePrefix))
    }

    @Test func optionDragWithoutTrackingStaysRectangular() throws {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 1.5)], modifiers: .option)
        #expect(harness.view.selection?.isRectangular == true)
        #expect(harness.copiedText() == "alpha\nsecon")
    }
}
