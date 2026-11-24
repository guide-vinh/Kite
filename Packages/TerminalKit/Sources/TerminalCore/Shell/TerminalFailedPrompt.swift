import Foundation

/// The prompt of a command that finished with a non-zero exit status (brief 49 Peer 4, FR-TERM-24): the failure mark
/// is drawn next to `line`. `line` is in the numbering of the `TerminalPromptRecord`s it came from.
public struct TerminalFailedPrompt: Sendable, Equatable, Hashable {
    public let line: Int
    public let exitStatus: Int32

    public init(line: Int, exitStatus: Int32) {
        self.line = line
        self.exitStatus = exitStatus
    }
}
