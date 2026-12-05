import Foundation

/// A single key the app presses in a session for the user (CHATSEND): Return, which submits what was typed or pasted
/// at an agent's prompt, Escape, which interrupts a working agent (Claude Code's Esc), and Control-C, which interrupts
/// the foreground program (the Run panel's Stop, AUDIT3 RN6). Pure.
public enum TerminalSessionKey: Sendable, Equatable, CaseIterable {
    case returnKey
    case escape
    case interrupt

    /// The bytes a terminal sends for the key without modifiers (the same in every keyboard mode): CR and ESC.
    public var bytes: [UInt8] {
        switch self {
        case .returnKey: [Self.carriageReturn]
        case .escape: [Self.escapeByte]
        case .interrupt: [Self.endOfText]
        }
    }

    private static let carriageReturn: UInt8 = 0x0D
    private static let escapeByte: UInt8 = 0x1B
    /// ETX, Control-C: the terminal's line discipline sends SIGINT to the foreground process group.
    private static let endOfText: UInt8 = 0x03
}
