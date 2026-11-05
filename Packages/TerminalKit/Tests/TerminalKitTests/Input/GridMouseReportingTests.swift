import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Mouse reporting on the real view (brief T11 B test 1, TE-IN-07): presses, drags and releases become the encoder's
/// bytes through `onInput`; Shift (or tracking off) selects instead and sends nothing; motion is reported once per
/// cell; the wheel sends button 64/65 reports.
@MainActor
struct GridMouseReportingTests {
    enum Encoding: CaseIterable {
        case legacy
        case sgr
    }

    nonisolated static let trackingModes = [1000, 1002, 1003]

    private static func harness(tracking: Int, encoding: Encoding) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed("\u{1B}[?\(tracking)h" + (encoding == .sgr ? "\u{1B}[?1006h" : ""))
        return harness
    }

    private static func encode(
        _ kind: MouseEventKind, _ button: MouseButton, column: Int, row: Int, modes: TerminalModes
    ) -> [UInt8] {
        MouseEncoder.encode(MouseEvent(kind: kind, button: button, column: column, row: row), modes: modes) ?? []
    }

    @Test(arguments: trackingModes, Encoding.allCases)
    func pressDragReleaseSendsTheEncoderBytes(tracking: Int, encoding: Encoding) throws {
        let harness = try Self.harness(tracking: tracking, encoding: encoding)
        try harness.drag(from: (2.5, 1.5), through: [(3.5, 1.5), (5.5, 2.5)])
        let modes = harness.engine.modes
        var expected = Self.encode(.press, .left, column: 2, row: 1, modes: modes)
        expected += Self.encode(.motion, .left, column: 3, row: 1, modes: modes)
        expected += Self.encode(.motion, .left, column: 5, row: 2, modes: modes)
        expected += Self.encode(.release, .left, column: 5, row: 2, modes: modes)
        #expect(harness.bytes == expected)
        #expect(harness.view.selection == nil)
        // Motion is reported only with 1002/1003.
        let motion = Self.encode(.motion, .left, column: 3, row: 1, modes: modes)
        #expect(motion.isEmpty == (tracking == 1000))
    }

    @Test func sgrButtonEventBytesAreConcrete() throws {
        let harness = try Self.harness(tracking: 1002, encoding: .sgr)
        try harness.drag(from: (2.5, 1.5), through: [(4.5, 1.5)])
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[<0;3;2M\u{1B}[<32;5;2M\u{1B}[<0;5;2m")
    }

    @Test func legacyPressAndReleaseBytesAreConcrete() throws {
        let harness = try Self.harness(tracking: 1000, encoding: .legacy)
        try harness.click(column: 0.5, row: 0.5)
        #expect(harness.bytes == [0x1B, 0x5B, 0x4D, 32, 33, 33, 0x1B, 0x5B, 0x4D, 35, 33, 33])
    }

    @Test(arguments: trackingModes)
    func shiftDragSelectsAndSendsNothing(tracking: Int) throws {
        let harness = try Self.harness(tracking: tracking, encoding: .sgr)
        harness.feed("hello world")
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)], modifiers: .shift)
        #expect(harness.bytes.isEmpty)
        #expect(harness.copiedText() == "hello")
    }

    @Test func trackingOffSelectsAndSendsNothing() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello world")
        try harness.drag(from: (6, 0.5), through: [(8, 0.5), (11, 0.5)])
        #expect(harness.bytes.isEmpty)
        #expect(harness.copiedText() == "world")
    }

    @Test func anyEventMotionIsReportedOncePerCell() throws {
        let harness = try Self.harness(tracking: 1003, encoding: .sgr)
        try harness.view.mouseMoved(with: harness.mouseEvent(.mouseMoved, column: 1.2, row: 0.5))
        try harness.view.mouseMoved(with: harness.mouseEvent(.mouseMoved, column: 1.8, row: 0.5))
        try harness.view.mouseMoved(with: harness.mouseEvent(.mouseMoved, column: 2.5, row: 0.5))
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[<35;2;1M\u{1B}[<35;3;1M")
    }

    @Test func buttonEventMotionIsReportedOncePerCell() throws {
        let harness = try Self.harness(tracking: 1002, encoding: .sgr)
        try harness.drag(from: (1.5, 0.5), through: [(1.9, 0.5), (1.1, 0.6), (2.5, 0.5)])
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[<0;2;1M\u{1B}[<32;3;1M\u{1B}[<0;3;1m")
    }

    @Test func noMotionWithoutTrackingOrButtonInNormalMode() throws {
        let harness = try Self.harness(tracking: 1000, encoding: .sgr)
        try harness.view.mouseMoved(with: harness.mouseEvent(.mouseMoved, column: 3.5, row: 0.5))
        #expect(harness.bytes.isEmpty)
    }

    @Test func wheelWithReportingSendsButtonReports() throws {
        let harness = try Self.harness(tracking: 1000, encoding: .sgr)
        harness.scroll(lines: 2)
        harness.scroll(lines: -1)
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[<64;1;1M\u{1B}[<64;1;1M\u{1B}[<65;1;1M")
        #expect(harness.view.viewport.isAtBottom)
    }

    @Test func wheelReportsAreCappedPerEvent() throws {
        let harness = try Self.harness(tracking: 1000, encoding: .sgr)
        harness.scroll(lines: 100)
        let report = "\u{1B}[<64;1;1M"
        #expect(harness.bytes.count == report.utf8.count * TerminalMouseConstants.maxWheelReportsPerEvent)
    }

    @Test func rightButtonIsReportedWithItsCode() throws {
        let harness = try Self.harness(tracking: 1000, encoding: .sgr)
        try harness.view.rightMouseDown(with: harness.mouseEvent(.rightMouseDown, column: 4.5, row: 2.5))
        try harness.view.rightMouseUp(with: harness.mouseEvent(.rightMouseUp, column: 4.5, row: 2.5))
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[<2;5;3M\u{1B}[<2;5;3m")
    }

    @Test func scrolledUpViewSelectsInsteadOfReporting() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 3)
        harness.feed("\u{1B}[?1000h\u{1B}[?1006h")
        #expect(harness.view.viewport.scrollOffset == 3)
        try harness.drag(from: (0, 0.5), through: [(5, 0.5)])
        #expect(harness.bytes.isEmpty)
        #expect(harness.view.hasSelection)
    }
}
