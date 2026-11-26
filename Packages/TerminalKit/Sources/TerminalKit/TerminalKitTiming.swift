/// Durations used by TerminalKit (CLAUDE.md §4: no inline magic numbers).
enum TerminalKitTiming {
    /// After `terminate()`, how long the shell gets to exit (PTY closed + SIGTERM) before SIGKILL.
    static let terminationGracePeriod: Duration = .seconds(2)
    /// Half a blink period of the terminal cursor: how long it stays on, then off (ADR 0031 D6).
    static let cursorBlinkInterval: Duration = .milliseconds(530)
    /// How often a selection drag outside the view scrolls the viewport and extends the selection (brief T11 B).
    static let selectionAutoScrollInterval: Duration = .milliseconds(50)
    /// SwiftTerm view (brief SEL1): how long after output the selection is checked against it, so a program frame that
    /// arrives in two reads is judged whole. Short enough that changed text loses its highlight within about a frame.
    static let selectionOutputCheckDelay: Duration = .milliseconds(30)
    /// How long the find bar waits after a query, option or output change before it searches (brief T12 B3), so
    /// typing and streaming output start one search, not one per keystroke or frame.
    static let findDebounce: Duration = .milliseconds(120)
    /// Longest time the view holds frames while a program has synchronized output (mode 2026) set; then it publishes
    /// anyway (spec TE-SEQ-19 / TE-REN-06: at most 150 ms).
    static let synchronizedOutputTimeout: Duration = .milliseconds(150)
    /// Shortest time between two accessibility notifications of one kind from a terminal view (`valueChanged`,
    /// `selectedTextChanged`, an output announcement; ADR 0031 D8): the first change posts at once, later ones within
    /// the interval are folded into one trailing post. Also how long after typed input a change on the cursor line
    /// counts as the echo of that typing (not announced).
    static let accessibilityNotifyInterval: Duration = .milliseconds(500)
    /// At most one visible bell per this interval (TE-SEC-06, ADR 0031 D9, SEC-13); `TerminalBellState` applies it. The
    /// flash (`Timing.terminalBellFlash*` in the App, about 0.4 s) is shorter, so a bell stream can never animate
    /// continuously.
    static let bellMinimumInterval: Duration = .seconds(1)
    /// How long the shell's output must stay quiet, after its first output, before a session's startup command is
    /// typed: the prompt is on screen by then in the normal case. See `TerminalStartupCommandGate`.
    static let startupCommandQuietInterval: Duration = .milliseconds(250)
    /// How long after the start a startup command is typed in any case (a shell that prints nothing, or never stops
    /// printing). The terminal keeps it as typeahead until the shell reads its first line.
    static let startupCommandMaximumWait: Duration = .seconds(5)
    /// How long the command history waits after a recorded command before it writes the file (FR-TERM-20), so a burst
    /// of commands is one write. `flush()` writes at once (app quit, project close).
    static let commandHistoryWriteDebounce: Duration = .seconds(1)
    /// SwiftTerm view: after output, the failed-command marks (FR-TERM-24) are read again once this interval has
    /// passed, so a stream of output chunks reads the prompt records a few times a second, not once per chunk. A scroll
    /// or a resize updates them at once.
    static let failureMarkOutputRefresh: Duration = .milliseconds(100)
    /// Shortest time between two PTY window-size changes of one session (`TerminalResizeCoalescing`, brief
    /// 50-peer-x2b A4). A drag, sidebar toggle or maximize changes the grid once per frame (60–120 Hz); with 80 ms the
    /// program gets at most about 12 SIGWINCH a second, a 250 ms sidebar animation gives 4 to 5, and each redraw of
    /// Ink or ratatui can finish before the next. The last size reaches the program at most 80 ms after the last
    /// change, under the ~100 ms a user reads as immediate; the screen itself reflows at once.
    static let resizeCoalesceInterval: Duration = .milliseconds(80)
    /// How long the hint of an image paste outside Claude Code and Codex stays (step 50 A8): long enough to read one
    /// short sentence, then it goes by itself. It never takes focus or a click.
    static let pasteHintDuration: Duration = .seconds(4)
    /// How long an agent turn stays open after a submitted prompt (G7, `TerminalScreen+AgentTurns`): the mark moves
    /// to the topmost row the agent prints on in that time. Claude Code and Codex echo the prompt into their transcript
    /// within a frame or two (≈ 16–100 ms); 1.5 s leaves room for a slow first frame on a loaded machine, while later
    /// output, printed below the echo, cannot move the mark anyway.
    static let agentTurnWindow: Duration = .milliseconds(1500)
    /// How long the row cue of a jump to an agent turn shows at full strength (G7): long enough to find the row after
    /// the view moved, short enough not to linger over the text.
    static let agentTurnCueHold: Duration = .milliseconds(900)
    /// How long the cue then fades out (none with Reduce Motion).
    static let agentTurnCueFade: Duration = .milliseconds(350)
}
