import Observation

/// The scrollback length chosen in Settings (`terminal.scrollbackLines`), shared by the composition root with the
/// Settings view model (which writes it) and `SwiftTermSessionProvider` (whose sessions follow it). SwiftTerm sessions
/// take a new value at once (`SwiftTermSession.followScrollback`); Kite engine sessions read it only when they start.
@MainActor
@Observable
public final class TerminalScrollbackLength {
    /// Lines of scrollback, clamped to `KiteTerminalOptions.scrollbackLineRange`.
    public var lines: Int {
        didSet {
            let clamped = Self.clamped(lines)
            if clamped != lines {
                lines = clamped
            }
        }
    }

    public init(lines: Int) {
        self.lines = Self.clamped(lines)
    }

    private static func clamped(_ lines: Int) -> Int {
        KiteTerminalOptions(scrollbackLines: lines).scrollbackLines
    }
}
