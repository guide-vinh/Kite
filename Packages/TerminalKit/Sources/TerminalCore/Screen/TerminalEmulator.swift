import Foundation

/// A `VTParser` feeding a `TerminalScreen`: raw PTY bytes in, screen state out (ADR 0031 D1).
public struct TerminalEmulator: Sendable {
    public private(set) var screen: TerminalScreen
    private var parser = VTParser()

    /// A blank screen of `columns` × `rows` (clamped as in `TerminalScreen.init`).
    public init(columns: Int, rows: Int) {
        screen = TerminalScreen(columns: columns, rows: rows)
    }

    /// Parses `bytes` and applies each action to the screen as it is produced (no intermediate action array).
    public mutating func feed(_ bytes: some Sequence<UInt8>) {
        // The parser is moved out while it runs so the sink can mutate `screen` without overlapping access to
        // `self`; a new `VTParser()` holds no buffers, so the swap copies nothing.
        var activeParser = parser
        parser = VTParser()
        activeParser.feed(bytes) { action in
            screen.apply(action)
        }
        parser = activeParser
    }

    /// Resizes the screen without reflow (see `TerminalScreen.resize(columns:rows:)`); the parser state is kept.
    public mutating func resize(columns: Int, rows: Int) {
        screen.resize(columns: columns, rows: rows)
    }

    /// Returns what changed on the screen since the last call and clears it.
    public mutating func takeChanges() -> TerminalScreenChanges {
        screen.takeChanges()
    }
}
