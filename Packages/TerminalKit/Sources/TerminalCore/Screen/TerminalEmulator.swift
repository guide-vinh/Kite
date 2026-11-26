import Foundation

/// A `VTParser` feeding a `TerminalScreen`: raw PTY bytes in, screen state out (ADR 0031 D1).
public struct TerminalEmulator: Sendable {
    public private(set) var screen: TerminalScreen
    private var parser = VTParser()

    /// A blank screen of `columns` × `rows` keeping up to `scrollbackLines` lines of scrollback (each clamped as in
    /// `TerminalScreen.init`), with the host's `configuration`.
    public init(
        columns: Int,
        rows: Int,
        scrollbackLines: Int = TerminalDefaults.scrollbackLines,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration()
    ) {
        screen = TerminalScreen(
            columns: columns,
            rows: rows,
            scrollbackLines: scrollbackLines,
            configuration: configuration
        )
    }

    /// A blank screen with the scrollback, style table, reply buffer and link table caps given as is (tests use small
    /// caps).
    init(
        columns: Int,
        rows: Int,
        scrollbackLineCap: Int,
        maxScrollbackBytes: Int,
        maxStyles: Int,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration(),
        maxPendingReplyBytes: Int = TerminalLimits.maxPendingReplyBytes,
        maxHyperlinks: Int = TerminalLimits.maxHyperlinks
    ) {
        screen = TerminalScreen(
            columns: columns,
            rows: rows,
            scrollbackLineCap: scrollbackLineCap,
            maxScrollbackBytes: maxScrollbackBytes,
            maxStyles: maxStyles,
            configuration: configuration,
            maxPendingReplyBytes: maxPendingReplyBytes,
            maxHyperlinks: maxHyperlinks
        )
    }

    /// The host's configuration; setting it (e.g. a theme change updating `reportColors`) applies from the next
    /// sequence on (see `TerminalScreen.updateConfiguration(_:)` for the cursor style).
    public var configuration: TerminalEmulatorConfiguration {
        get { screen.configuration }
        set { screen.updateConfiguration(newValue) }
    }

    /// The bytes to write to the PTY, in order (answers to queries); empties the buffer.
    public mutating func takeReplies() -> [UInt8] {
        screen.takeReplies()
    }

    /// What changed for the host since the last call (title, working directory, bells, allowed clipboard write);
    /// resets it.
    public mutating func takeHostChanges() -> TerminalHostChanges {
        screen.takeHostChanges()
    }

    /// The window title, sanitized; empty when no program set one.
    public var title: String {
        screen.title
    }

    /// The OSC 7 working directory (an absolute path, never opened here), or `nil`.
    public var workingDirectory: String? {
        screen.workingDirectory
    }

    /// The OSC 8 link of `linkID` (from `TerminalCell.linkID`), or `nil`.
    public func hyperlink(for linkID: UInt16) -> TerminalHyperlink? {
        screen.hyperlink(for: linkID)
    }

    /// The cursor's shape and blink (DECSCUSR, mode 12).
    public var cursorStyle: ScreenCursorStyle {
        screen.cursorStyle
    }

    /// Sequences recognised and deliberately left without effect.
    public var ignoredSequenceCount: Int {
        screen.ignoredSequenceCount
    }

    /// Sequences not recognised at all.
    public var unhandledSequenceCount: Int {
        screen.unhandledSequenceCount
    }

    /// Parses `bytes` and applies each action to the screen as it is produced (no intermediate action array).
    public mutating func feed(_ bytes: some Sequence<UInt8>) {
        screen.workDone = 0
        // The parser is moved out while it runs so the sink can mutate `screen` without overlapping access to
        // `self`; a new `VTParser()` holds no buffers, so the swap copies nothing.
        var activeParser = parser
        parser = VTParser()
        // Contiguous input (arrays, slices, Data) takes the buffer path, which prints runs of printable ASCII in
        // one call each (`VTParser+ASCII`); other sequences go action by action.
        let handledContiguously: Void? = bytes.withContiguousStorageIfAvailable { buffer in
            activeParser.feed(buffer, into: &screen)
        }
        if handledContiguously == nil {
            activeParser.feed(bytes) { action in
                screen.apply(action)
            }
        }
        parser = activeParser
    }

    /// Parses `bytes` from the start until all are parsed or the screen did `workBudget` cells of work (written,
    /// blanked or shifted; see `TerminalLimits.maxFeedWork`), and returns how many bytes it parsed: at least one
    /// when `bytes` is not empty. Feeding the rest later gives exactly the state one `feed(_:)` of all of them would.
    /// The work of one call is at most `workBudget` plus one sequence's work (`lastFeedWork`).
    public mutating func feed(_ bytes: UnsafeBufferPointer<UInt8>, workBudget: Int) -> Int {
        screen.workDone = 0
        screen.workBudget = workBudget
        defer { screen.workBudget = Int.max }
        var activeParser = parser
        parser = VTParser()
        let parsed = activeParser.feed(bytes, into: &screen)
        parser = activeParser
        return parsed
    }

    /// The work the last feed did, in cells written, blanked or shifted (tests and the engine's measurements).
    public var lastFeedWork: Int {
        screen.workDone
    }

    /// Resizes the screen, reflowing the normal screen and the scrollback when the width changes (see
    /// `TerminalScreen.resize(columns:rows:)`); the parser state is kept.
    public mutating func resize(columns: Int, rows: Int) {
        screen.resize(columns: columns, rows: rows)
    }

    /// Clear Terminal (⌘K, brief 49 Peer 4): see `TerminalScreen.clearTerminal()`. The parser state is kept, so a
    /// sequence the program split across reads is not broken.
    public mutating func clearTerminal() {
        screen.clearTerminal()
    }

    /// G7 agent turns (`TerminalScreen+AgentTurns`): arm a turn at a submitted prompt, confirm it once the foreground
    /// program is known to be an agent, close (settle) or cancel it.
    public mutating func armAgentTurn() {
        screen.armAgentTurn()
    }

    public mutating func confirmAgentTurn() {
        screen.confirmAgentTurn()
    }

    public mutating func closeAgentTurn() {
        screen.closeAgentTurn()
    }

    public mutating func cancelAgentTurn() {
        screen.cancelAgentTurn()
    }

    /// The style of the cell at `row`, `column` (0-based, must be inside the screen).
    public func style(atRow row: Int, column: Int) -> TerminalStyle {
        screen.style(atRow: row, column: column)
    }

    /// The style of `cell`, a cell of this emulator's screen.
    public func style(of cell: TerminalCell) -> TerminalStyle {
        screen.style(of: cell)
    }

    /// Sets the scrollback length while the screen runs (a Settings change, brief KE-C item 3); see
    /// `TerminalScreen.setScrollbackLines(_:)`.
    public mutating func setScrollbackLines(_ lines: Int) {
        screen.setScrollbackLines(lines)
    }

    /// Lines in the scrollback.
    public var scrollbackCount: Int {
        screen.scrollbackCount
    }

    /// The scrollback line at `index`, 0 = oldest (see `TerminalScreen.scrollbackLine(at:)`).
    public func scrollbackLine(at index: Int) -> TerminalScrollbackLine {
        screen.scrollbackLine(at: index)
    }

    /// Returns what changed on the screen since the last call and clears it.
    public mutating func takeChanges() -> TerminalScreenChanges {
        screen.takeChanges()
    }
}
