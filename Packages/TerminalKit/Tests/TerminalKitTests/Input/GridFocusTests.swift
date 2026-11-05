import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Focus reports (TE-IN-13): with mode 1004 set, gaining focus sends `CSI I` and losing it `CSI O`, never the same
/// state twice in a row; without 1004 nothing is sent. Window key state comes from the `isWindowKey` seam and is
/// applied through the real key-state hook (`updateWindowKeyState`).
@MainActor
struct GridFocusTests {
    private static let focusIn: [UInt8] = [0x1B, 0x5B, 0x49]
    private static let focusOut: [UInt8] = [0x1B, 0x5B, 0x4F]

    private static func harness() throws -> (GridInputHarness, WindowKeySetting) {
        let harness = try GridInputHarness()
        let setting = WindowKeySetting()
        harness.view.isWindowKey = { _ in setting.isKey }
        return (harness, setting)
    }

    @Test func withoutFocusReportingNothingIsSent() throws {
        let (harness, setting) = try Self.harness()
        setting.isKey = true
        harness.view.updateWindowKeyState()
        setting.isKey = false
        harness.view.updateWindowKeyState()
        #expect(harness.bytes.isEmpty)
    }

    @Test func windowKeyChangesAreReportedOnce() throws {
        let (harness, setting) = try Self.harness()
        harness.feed("\u{1B}[?1004h")
        setting.isKey = true
        harness.view.updateWindowKeyState()
        #expect(harness.bytes == Self.focusIn)
        harness.view.updateWindowKeyState()
        #expect(harness.bytes == Self.focusIn, "a repeated gain sends nothing")
        setting.isKey = false
        harness.view.updateWindowKeyState()
        #expect(harness.bytes == Self.focusIn + Self.focusOut)
    }

    @Test func firstResponderChangesAreReported() throws {
        let (harness, setting) = try Self.harness()
        harness.feed("\u{1B}[?1004h")
        setting.isKey = true
        harness.view.updateWindowKeyState()
        harness.clearBytes()
        harness.window.makeFirstResponder(nil)
        #expect(harness.bytes == Self.focusOut)
        harness.window.makeFirstResponder(harness.view)
        #expect(harness.bytes == Self.focusOut + Self.focusIn)
    }

    @Test func notKeyWindowIsNotFocusedEvenAsFirstResponder() throws {
        let (harness, _) = try Self.harness()
        harness.feed("\u{1B}[?1004h")
        harness.window.makeFirstResponder(nil)
        harness.window.makeFirstResponder(harness.view)
        harness.view.updateWindowKeyState()
        #expect(harness.bytes.isEmpty)
    }
}
