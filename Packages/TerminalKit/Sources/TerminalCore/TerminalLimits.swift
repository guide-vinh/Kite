import Foundation

/// Hard limits that keep the emulator core bounded against hostile or broken output (CLAUDE.md §4).
public enum TerminalLimits {
    private static let bytesPerKiB = 1024

    /// Most parameters kept in one CSI/DCS sequence (ADR 0031 D3).
    public static let maxParameters: Int = 32
    /// Largest value a single parameter is clamped to (ADR 0031 D3).
    public static let maxParameterValue: Int = 65535
    /// Most intermediate bytes kept in one escape/CSI/DCS sequence (ADR 0031 D3).
    public static let maxIntermediates: Int = 4
    /// Largest OSC payload in bytes, 4 KiB (ADR 0031 D3).
    public static let maxOSCPayloadBytes: Int = 4 * bytesPerKiB
    /// Largest OSC 8 hyperlink URI in bytes, 2 KiB (ADR 0031 D3).
    public static let maxHyperlinkURIBytes: Int = 2 * bytesPerKiB
    /// Largest DCS payload in bytes, 4 KiB; the rest is ignored to its end (ADR 0031 D3).
    public static let maxDCSPayloadBytes: Int = 4 * bytesPerKiB
    /// Most columns a screen has; larger sizes are clamped (brief T4, bounds the grid's memory).
    public static let maxColumns: Int = 1024
    /// Most rows a screen has; larger sizes are clamped (brief T4, bounds the grid's memory).
    public static let maxRows: Int = 512
    /// Most Unicode scalars stored in one cell cluster (ADR 0031 D4).
    public static let maxScalarsPerCell: Int = 8
    /// Scrollback memory cap per session in bytes, 64 MiB (ADR 0031 D4, DECISIONS 2026-11-04 Q1).
    public static let maxScrollbackBytes: Int = 64 * bytesPerKiB * bytesPerKiB
    /// Most distinct styles interned per emulator, including the default; when full, unused styles are compacted
    /// away and a new style that still does not fit is drawn with the default style (brief T6, TE-SEC-06).
    public static let maxStyles: Int = 65536
    /// Longest window title kept after sanitising, in characters (ADR 0031 D9).
    public static let maxTitleLength: Int = 256
    /// Most OSC 8 hyperlinks kept per session (ADR 0031 D9). When the table is full, links no cell of either screen
    /// uses are compacted away; a new link that still does not fit is not stored (brief T7 round B).
    public static let maxHyperlinks: Int = 4096
    /// Reply bytes held for the PTY until the host takes them, 64 KiB (brief T7, TE-SEC-06). The longest reply
    /// (DECRQSS for a style with every attribute and three RGB colours) is under 100 bytes, so this holds over 600
    /// replies; the host drains the buffer after every read, so only a flood of queries in one read reaches it. A
    /// reply that does not fit is dropped whole and counted.
    public static let maxPendingReplyBytes: Int = 64 * bytesPerKiB
    /// Longest XTVERSION name and version, each, in characters after filtering (brief T7).
    public static let maxIdentityFieldLength: Int = 64
    /// Most titles the title stack (`CSI 22 t` / `CSI 23 t`) holds; a push on a full stack drops the oldest
    /// (ADR 0031 D5, TE-SEQ-26).
    public static let maxTitleStackDepth: Int = 10
    /// Longest OSC 8 `id=` value in bytes (brief T7 round B). Ids are opaque keys that only need to be unique per
    /// program; 256 bytes is far more than any generator uses, and keeps the shared-link index small.
    public static let maxHyperlinkIDBytes: Int = 256
    /// Longest OSC 7 working directory in bytes after percent-decoding: 1024, macOS `PATH_MAX` (brief T7 round B).
    public static let maxWorkingDirectoryBytes: Int = 1024
    /// Largest paste in bytes after encoding, 8 MiB (step 50 A13, FR-TERM-71; was 512 KiB, brief T11 A8, TE-IN-11):
    /// a big log pasted into Claude Code or Codex goes through on both engines, as SwiftTerm already sent any size.
    /// Half the PTY writer's pending input cap (`PTYLimits.maxPendingInput`, 16 MiB), so a whole paste always fits
    /// behind what is already waiting and is never cut by the writer. A larger paste is refused whole with the
    /// notice, never truncated: a cut paste can run half a command, and text that big belongs in a file.
    public static let maxPasteBytes: Int = 8 * bytesPerKiB * bytesPerKiB
    /// Most cursor-key presses one alternate-scroll call sends (brief T11 A5, TE-IN-08): a fast trackpad fling can
    /// report many lines in one event; 64 presses (at most 192 bytes) still scroll a pager by more than a screen.
    public static let maxAlternateScrollLines: Int = 64
    /// Most cells a double-click word grows by in each direction (brief T11 A6): 64 rows of the widest screen. Bounds
    /// the time a double-click takes in a soft-wrapped run of millions of blanks or letters.
    public static let maxWordSelectionCells: Int = 64 * maxColumns
    /// Most rows one URL detection scans around a hit (brief T12 A2): the logical line is cut to this window, half
    /// above the hit row at most. 128 rows hold a `maxHyperlinkURIBytes` URL on a screen 16 columns wide, and bound
    /// the work of one hover in a soft-wrapped run of millions of cells.
    public static let maxLinkDetectionRows: Int = 128
    /// Longest path, in UTF-8 bytes, `TerminalPathLocationDetector` reports in a `path:line[:col]` (brief 49 P3): the
    /// macOS `PATH_MAX`; a longer run cannot name a file.
    public static let maxPathLocationBytes: Int = 1024
    /// The most times one REP (`CSI n b`) repeats a character on a screen of `columns` × `rows`: one screen of
    /// cells (brief T18 F3, the cap REP had since T5, now named). A larger count only scrolls the same character
    /// through the scrollback, and the parser already clamps the count to `maxParameterValue`.
    public static func maxRepeatCount(columns: Int, rows: Int) -> Int {
        columns * rows
    }

    /// Screens of work (cells written, blanked or shifted) after which one REP stops (brief T18 fix round 1). A REP
    /// of up to `maxRepeatCount` characters in replace mode does at most 4 screens plus one row (2 cells per wide
    /// character, and as many cells again scrolled into the scrollback), so it is never cut; in insert mode every
    /// character shifts the rest of its row, so a REP of one screen at 1024 × 512 would shift about 5 × 10^8
    /// cells for 9 input bytes. This cap stops that.
    public static let maxRepeatWorkScreens: Int = 5

    /// Work (cells written, blanked or shifted) after which one bounded feed stops parsing, so the engine can
    /// release its lock and let the view take a frame (brief T18 fix round 1, ADR 0031 D2/D10: the main thread
    /// never stalls > 50 ms): two screens of the largest grid, about 1 M cells. Plain output never reaches it within
    /// one 16 KiB parse slice unless it is mostly line feeds; a slice of amplifying sequences (REP, ED, SU, IL,
    /// DECALN, line feeds at the bottom …) is cut into several lock holds. Measured in Release at 1024 × 512 with
    /// the scrollback full (report T18 fix round 1): the slowest hold took at most 5.9 ms (REP), against about 1.6 s
    /// for a whole slice of ED 2 parsed in one hold (9.2 s for REP in insert mode before `maxRepeatWorkScreens`).
    public static let maxFeedWork: Int = 2 * maxColumns * maxRows

    /// Most cells of one logical line that a width change rejoins and wraps again (brief T18 fix round 1, SEC-02):
    /// one screen of the largest grid. A longer run without a line break (`cat` of a minified file) is reflowed in
    /// parts of at most this size, the soft wrap between two parts treated as a hard break, so a resize never builds
    /// the whole run as `ReflowCell`s on the main thread. A `ReflowCell` is 40 bytes (stride, measured in
    /// `ReflowLineCapTests`), so one line at the cap is 20 MiB, and as much again once wrapped into rows; without
    /// the cap a line filling the 64 MiB scrollback (about 9.6 M cells) took about 2 × 384 MB (report T18 fix
    /// round 1).
    public static let maxReflowLineCells: Int = maxColumns * maxRows

    /// Most matches one find collects (brief T12 A4, TE-IN-12); one more match sets `isTruncated` and stops the
    /// search, so the match list and the highlight work stay bounded.
    public static let maxFindMatches: Int = 10000

    /// Longest command line a shell integration `E` mark may carry, in bytes after unescaping (brief 49 Peer 1);
    /// a longer one is dropped, never cut. On Kite's own terminal the mark must also fit in `maxOSCPayloadBytes`.
    public static let maxShellCommandBytes: Int = 8 * bytesPerKiB

    /// Most OSC 633 payloads kept for the host between two takes of the host changes (brief 49 Peer 1); later ones
    /// are dropped. One command sends four, so this covers far more commands than one wake can see; it bounds what
    /// a program flooding marks can make the session hold (64 × `maxOSCPayloadBytes`).
    public static let maxPendingShellIntegrationPayloads: Int = 64

    /// Most OSC 9 / OSC 777 payloads kept for the host between two takes of the host changes (step 50 A3); later ones
    /// are dropped. An agent sends a few per second at most; this bounds a flood (16 × `maxOSCPayloadBytes`).
    public static let maxPendingAgentPayloads: Int = 16
}
