import AppKit
import Carbon.HIToolbox
@testable import TerminalKit
import Testing

/// Step 50 A1 (FR-TERM-33) on the own terminal: the emulator has no kitty keyboard protocol (it swallows `CSI > u`,
/// `CSI < u` and `CSI ? u`), so a program pushing or popping flags changes nothing: Shift-Return sends ESC CR with the
/// setting on and CR with it off before the push, after it and after the pop. Real key-downs through `keyDown`.
@MainActor
struct GridShiftReturnKittyTests {
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]
    private static let returnKey = UInt16(kVK_Return)
    private static let pop = "\u{1B}[<u"

    @Test(arguments: ["\u{1B}[>1u", "\u{1B}[>5u", "\u{1B}[>31u"], [true, false])
    func pushAndPopChangeNothing(push: String, setting: Bool) throws {
        let harness = try GridInputHarness()
        harness.view.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: setting) }
        let expected = setting ? Self.escapeReturn : Self.carriageReturn
        for output in ["", push, Self.pop] {
            harness.feed(output)
            harness.clearBytes()
            try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
            #expect(harness.bytes == expected, "after \(output.debugDescription), setting \(setting)")
        }
    }
}
