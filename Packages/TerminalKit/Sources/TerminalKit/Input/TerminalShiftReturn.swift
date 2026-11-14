import AppKit
import Carbon.HIToolbox

/// Shift-Return as a "new line" key (`TerminalInputBehavior.shiftReturnSendsNewline`), shared by both engines: which
/// key-down it is and the bytes it sends. Keypad Enter, and Return with Control, Option or Command, are not it.
enum TerminalShiftReturn {
    private static let escape: UInt8 = 0x1B
    private static let carriageReturn: UInt8 = 0x0D
    /// ESC CR: Meta-Return, which Claude Code (and readline-style line editors) read as "insert a new line".
    static let newlineBytes: [UInt8] = [escape, carriageReturn]
    /// The modifiers that decide the match; Caps Lock, Fn and the numeric-pad flag do not count.
    private static let decidingModifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    /// True for a key-down of the main Return key with Shift as the only deciding modifier.
    static func matches(_ event: NSEvent) -> Bool {
        event.type == .keyDown
            && Int(event.keyCode) == kVK_Return
            && event.modifierFlags.intersection(decidingModifiers) == .shift
    }
}
