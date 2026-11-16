import AppKit
import Carbon.HIToolbox
@testable import TerminalKit
import Testing

/// Step 50 x1a2 (kitty flags risk, FR-TERM-33): Control-C on the SwiftTerm view after a program pushed kitty keyboard
/// flags (`CSI > 1 u`, `CSI > 5 u`, `CSI > 31 u`) straight into SwiftTerm (`feed`, not the pty path). A real
/// `NSEvent` key-down (characters U+0003, unmodified "c", virtual key C) through `keyDown`; bytes from
/// `TerminalInputHarness`. Pins SwiftTerm's encoding (measured): 0x03 without flags, `CSI 99;5u` with any flags,
/// which is why Kite keeps the push from reaching SwiftTerm on the pty path (`SwiftTermKittyPushFilterTests`).
@MainActor
struct SwiftTermKittyControlCTests {
    static let interrupt: [UInt8] = [0x03]
    /// `CSI 99 ; 5 u`: key 99 ("c"), modifiers 1 + Control (4).
    static let kittyControlC = Array("\u{1B}[99;5u".utf8)

    static func controlC(in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .control,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "\u{3}", charactersIgnoringModifiers: "c", isARepeat: false, keyCode: UInt16(kVK_ANSI_C)
        ))
    }

    @Test(arguments: TerminalKeyboardMode.allCases)
    func controlCBytesFollowTheFlags(mode: TerminalKeyboardMode) throws {
        let harness = try TerminalInputHarness(mode: mode)
        #expect(harness.view.getTerminal().keyboardEnhancementFlags.isEmpty == (mode == .legacy))
        try harness.view.keyDown(with: Self.controlC(in: harness.window))
        let expected = mode == .legacy ? Self.interrupt : Self.kittyControlC
        #expect(harness.bytes == expected, "\(mode): \(harness.bytes)")
    }
}
