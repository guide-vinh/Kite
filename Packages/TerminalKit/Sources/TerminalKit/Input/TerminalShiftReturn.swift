import AppKit
import Carbon.HIToolbox
import CoreKit

/// Shift-Return as a "new line" key (`TerminalInputBehavior.shiftReturnSendsNewline`), shared by both engines: which
/// key-down it is and the bytes it sends. Keypad Enter, and Return with Control, Option or Command, are not it.
enum TerminalShiftReturn {
    private static let escape: UInt8 = 0x1B
    private static let carriageReturn: UInt8 = 0x0D
    private static let lineFeed: UInt8 = 0x0A
    /// ESC CR: Meta-Return, which Claude Code (and readline-style line editors) read as "insert a new line".
    static let newlineBytes: [UInt8] = [escape, carriageReturn]
    /// ⌃J (LF): Codex's own "insert a new line" key. One byte, so it can never reach Codex split into Esc and then
    /// Return, which submits (measured on Codex 0.160.0, CODEXNL ADR 2026-12-02).
    static let codexNewlineBytes: [UInt8] = [lineFeed]
    /// The modifiers that decide the match; Caps Lock, Fn and the numeric-pad flag do not count.
    private static let decidingModifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    /// True for a key-down of the main Return key with Shift as the only deciding modifier.
    static func matches(_ event: NSEvent) -> Bool {
        event.type == .keyDown
            && Int(event.keyCode) == kVK_Return
            && event.modifierFlags.intersection(decidingModifiers) == .shift
    }

    /// The new-line bytes for the agent in the foreground: ⌃J for Codex, ESC CR for Claude Code and everything else.
    static func newlineBytes(for agent: AgentToolKind?) -> [UInt8] {
        agent == .codex ? codexNewlineBytes : newlineBytes
    }
}
