import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// When output or a resize drops the selection (brief T11 B test 5, ADR 0031 D7: "selection survives output until
/// the selected rows change").
@MainActor
struct GridSelectionClearingTests {
    private static func selectedHello() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed("hello\r\nworld\r\n")
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)])
        #expect(harness.copiedText() == "hello")
        return harness
    }

    @Test func rewritingASelectedRowClearsIt() throws {
        let harness = try Self.selectedHello()
        harness.feed("\u{1B}7\u{1B}[1;1Hxx\u{1B}8")
        harness.passSelectionCheckDelay() // KE-A fix round 1: other text clears after the check delay.
        #expect(harness.view.selection == nil)
    }

    @Test func outputOnOtherRowsKeepsIt() throws {
        let harness = try Self.selectedHello()
        harness.feed("\u{1B}7\u{1B}[5;1Hzz\u{1B}8more")
        #expect(harness.copiedText() == "hello")
    }

    @Test func scrollingOutputKeepsItOnItsText() throws {
        let harness = try Self.selectedHello()
        harness.feedLines(40)
        #expect(harness.copiedText() == "hello")
    }

    @Test func resizeClearsIt() throws {
        let harness = try Self.selectedHello()
        harness.window.setContentSize(NSSize(width: 400, height: 200))
        harness.view.renderNextFrame()
        #expect(harness.view.selection == nil)
    }

    @Test func screenSwitchClearsIt() throws {
        let harness = try Self.selectedHello()
        harness.feed("\u{1B}[?1049h")
        #expect(harness.view.selection == nil)
    }
}
