/// One captured zsh prompt resize (brief G1-B2): what zsh wrote at `fromColumns`, and what it wrote after the PTY
/// changed to `toColumns` (its SIGWINCH redraw). `promptLines` are the logical lines zsh draws, in order; the redraw
/// leaves exactly these lines, wrapped at `toColumns`, with the cursor after the last one.
public struct ZshResizeCase: Sendable, CustomStringConvertible {
    public let name: String
    public let fromColumns: Int
    public let toColumns: Int
    /// zsh's output from its start to the idle prompt (with any typed text echoed), at `fromColumns`.
    public let start: String
    /// zsh's output after `TIOCSWINSZ` to `toColumns`.
    public let winch: String
    public let promptLines: [String]

    public var startBytes: [UInt8] {
        Array(start.utf8)
    }

    public var winchBytes: [UInt8] {
        Array(winch.utf8)
    }

    public var description: String {
        name
    }
}
