import TerminalCore

/// Size limits for text that programs in the terminal control (CLAUDE.md §4: no inline numbers).
public enum TerminalKitLimits {
    /// Longest window title (OSC 0 / 2) kept, in characters (grapheme clusters) after sanitizing. Longer titles are
    /// cut at a cluster boundary. Long enough for any real title; keeps a tab from holding a huge string.
    public static let maxTitleLength = 256
    /// Longest link opened on ⌘-click, in **UTF-8 bytes**. Longer links are ignored, never truncated. 2048 is the
    /// common practical URL limit; nothing a user means to click is longer.
    public static let maxLinkLength = 2048
    /// Longest link target the ⌘-hover tooltip shows, in characters (brief T12 B1); longer ones are cut and end in
    /// `linkToolTipEllipsis`.
    static let maxLinkToolTipLength = 120
    /// Ends a cut tooltip.
    static let linkToolTipEllipsis = "…"
    /// Most (scalar, face) → glyph entries the renderer keeps; the cache is emptied when it would grow past this.
    /// A screenful of distinct characters is far below it, so a full cache only means unusual churn.
    static let maxCachedGlyphs = 4096
    /// Most shaped clusters (base + marks, ZWJ sequences) the renderer keeps, emptied like `maxCachedGlyphs`.
    static let maxCachedClusters = 1024
    /// Most (colour, alpha) → `CGColor` entries the renderer keeps, emptied like `maxCachedGlyphs`. A screen of
    /// 256-colour and truecolor output uses a few hundred at most.
    static let maxCachedColors = 1024
    /// Most IOSurfaces a terminal view's layer cycles through (round B5): the one shown, the one drawn next, and one
    /// more while the window server still reads the previous one. At the limit the oldest is drawn into anyway.
    static let maxLayerSurfaces = 3
    /// Longest announcement of new terminal output posted for VoiceOver, in characters (grapheme clusters); longer
    /// output is cut at a cluster boundary (brief T15). About half a minute of speech: enough for a few lines of
    /// output, short enough that a flood of output does not keep VoiceOver talking.
    static let maxAccessibilityAnnouncementLength = 500
    /// Largest DECSCUSR parameter `TerminalCursorStyleScanner` keeps; longer digit runs stay at it (only 0–6 mean a
    /// style), so a flood of digits cannot overflow.
    static let maxScannedCursorStyleParameter = 9999
    /// Most prompts a SwiftTerm session tracks by line (brief 49 Peer 1); the oldest go first. More than the largest
    /// scrollback holds prompts of one line each.
    static let maxTrackedPrompts = 10000
    /// Most commands one project's history keeps (FR-TERM-20); the oldest go first.
    static let maxCommandHistoryEntries = 1000
    /// Most project histories kept (FR-TERM-20); the least recently written files go first.
    static let maxCommandHistoryProjects = 200
    /// Longest command the history keeps, in UTF-8 bytes (8 KiB, as `TerminalLimits.maxShellCommandBytes`); longer
    /// ones are not stored at all, never cut.
    static let maxCommandHistoryCommandBytes = 8 * 1024
    /// Most bytes of a restored tab's saved output SwiftTerm parses in one main-actor turn (fix round 2, N5): 16 KiB
    /// (as `PTYLimits.parseSlice`), about 7 ms in a debug build, so a turn stays far within the 50 ms stall budget.
    static let maxRestoredFeedSliceBytes = 16 * 1024
    /// Most bytes `TerminalKittyKeyboardFilter` holds while a possible kitty keyboard sequence is still open (step 50
    /// x1a2): `ESC [ = 31 ; 3` is 7, so 32 covers any real one; a longer run of digits passes on unchanged.
    static let maxHeldKittyKeyboardSequenceBytes = 32
    /// Most bytes `TerminalAgentOSCFilter` holds of one OSC 9 or 777 (step 50 follow-up f1): the payload cap both
    /// engines read (`TerminalLimits.maxOSCPayloadBytes`, 4 KiB) plus room for `ESC ] 777 ;` and the terminator. A
    /// longer sequence is passed on to SwiftTerm unchanged, so the filter never holds output for long.
    static let maxHeldAgentOSCBytes = TerminalLimits.maxOSCPayloadBytes + agentOSCFramingBytes
    /// `ESC ] 777 ;` (6 bytes) and `ESC \` (2), rounded up.
    static let agentOSCFramingBytes = 16
    /// Lines of the old view a scrollback page key keeps in view (KX-03, both engines): one line, so reading goes on
    /// from the line last seen at the other edge, as in `less` and the editors' page keys.
    static let scrollbackPageOverlapLines = 1
    /// Most image paths of one tab's output `TerminalPrintedImages` checks on disk (G11): the newest ones. Each costs
    /// a few `stat` calls off the main actor; an agent prints tens of renders per task, not thousands.
    static let maxPrintedImagePaths = 2000
    /// Most images the viewer steps through for one tab (G11): the newest printed.
    static let maxPrintedImages = 500
}
