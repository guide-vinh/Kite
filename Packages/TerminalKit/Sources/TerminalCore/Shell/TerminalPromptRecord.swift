import Foundation

/// One prompt on the normal screen or in its scrollback, read from the rows' shell marks (brief 49 Peer 1): where it
/// starts, where its command's output started (`C`) and where the command finished (`D`) with its exit status. Lines
/// are absolute line numbers (`TerminalScreen+Scrollback`).
public struct TerminalPromptRecord: Sendable, Equatable {
    public let promptLine: Int
    /// `nil` until the command at this prompt started (or when its `C` row left the scrollback).
    public internal(set) var commandStartLine: Int?
    /// `nil` until the command finished.
    public internal(set) var commandFinishedLine: Int?
    /// The finished command's status; `nil` while running or when its `D` mark carried none.
    public internal(set) var exitStatus: Int32?

    public init(
        promptLine: Int,
        commandStartLine: Int? = nil,
        commandFinishedLine: Int? = nil,
        exitStatus: Int32? = nil
    ) {
        self.promptLine = promptLine
        self.commandStartLine = commandStartLine
        self.commandFinishedLine = commandFinishedLine
        self.exitStatus = exitStatus
    }
}
