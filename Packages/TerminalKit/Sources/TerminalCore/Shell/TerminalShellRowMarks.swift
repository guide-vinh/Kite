import Foundation

/// The OSC 133 marks a row carries (brief 49 Peer 1): a prompt started on it (`A`), a command's output started on it
/// (`C`), a command finished on it (`D`, with its exit status). Kept on `TerminalRow` and `TerminalScrollbackLine`, so
/// scrolling, reflow and the scrollback cap carry them with the row's text.
///
/// Packed into 32 bits so a scrollback line stays 32 bytes: three flags, a "has exit status" flag, and the exit
/// status as a signed 24-bit value (shell statuses are 0 … 255; a status outside ±2^23 is clamped).
public struct TerminalShellRowMarks: Sendable, Equatable, Hashable {
    private static let promptStartBit: UInt32 = 1 << 0
    private static let commandStartBit: UInt32 = 1 << 1
    private static let commandFinishedBit: UInt32 = 1 << 2
    private static let hasExitBit: UInt32 = 1 << 3
    private static let flagMask: UInt32 = 0xFF
    private static let exitShift: UInt32 = 8
    private static let exitBits = 24
    static let maxStoredExit = Int32((1 << (exitBits - 1)) - 1)
    static let minStoredExit = -Int32(1 << (exitBits - 1))

    private var raw: UInt32 = 0

    public init() {}

    /// No mark at all.
    public var isEmpty: Bool {
        raw == 0
    }

    public var isPromptStart: Bool {
        raw & Self.promptStartBit != 0
    }

    public var isCommandStart: Bool {
        raw & Self.commandStartBit != 0
    }

    public var isCommandFinished: Bool {
        raw & Self.commandFinishedBit != 0
    }

    /// The exit status of the `D` mark on this row, when it carried one.
    public var exitStatus: Int32? {
        guard raw & Self.hasExitBit != 0 else {
            return nil
        }
        // Arithmetic shift of the 24-bit field back from the top restores its sign.
        return Int32(bitPattern: raw & ~Self.flagMask) >> Int32(Self.exitShift)
    }

    mutating func markPromptStart() {
        raw |= Self.promptStartBit
    }

    mutating func markCommandStart() {
        raw |= Self.commandStartBit
    }

    /// Marks a finished command; a later `D` on the same row replaces the status.
    mutating func markCommandFinished(exit: Int32?) {
        raw = (raw & Self.flagMask & ~Self.hasExitBit) | Self.commandFinishedBit
        guard let exit else {
            return
        }
        let clamped = min(max(exit, Self.minStoredExit), Self.maxStoredExit)
        raw |= Self.hasExitBit | (UInt32(bitPattern: clamped) << Self.exitShift)
    }

    /// The marks of both (reflow joins rows into one line): every flag of either, and `later`'s exit status when it
    /// finished a command, else this one's.
    func merged(with later: TerminalShellRowMarks) -> TerminalShellRowMarks {
        guard !later.isEmpty else {
            return self
        }
        var result = self
        result.raw |= later.raw & (Self.promptStartBit | Self.commandStartBit)
        if later.isCommandFinished {
            result.markCommandFinished(exit: later.exitStatus)
        }
        return result
    }
}
