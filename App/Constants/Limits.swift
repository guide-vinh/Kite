import CoreKit

/// Every count and size limit used by the app.
enum Limits {
    /// Number of entries kept in the recent projects list; the oldest is dropped beyond this.
    static let maxRecentProjects = 10
    /// Number of hex digits of a commit id shown for a detached HEAD (git's default abbreviation).
    static let shortObjectIDLength = 7
    /// Lines the Get Info file name may wrap to before it is tail-truncated.
    static let detailTitleMaxLines = 2
    /// Real file icons kept per workspace (`FileIconStore`). Regular files are cached by type, so a few dozen entries
    /// cover most projects; the rest of the room is for packages, which are cached by path.
    static let fileIconCacheSize = 256
    /// Files larger than this (bytes) open read-only and without syntax highlighting (CLAUDE.md §7): 2 MiB keeps
    /// highlighting and typing fast.
    static let maxEditableFileSize: Int64 = 2 * 1024 * 1024
    /// Files larger than this (bytes) are not loaded into the editor at all (Get Info with a notice): 20 MiB caps the
    /// memory of read-only viewing.
    static let maxLoadableFileSize: Int64 = 20 * 1024 * 1024
    /// Characters of a file's start searched for its first line (the shebang used to detect the language).
    static let editorFirstLineScanLength = 512
    /// The editor's size limits, as the text file service takes them.
    static let textFiles = TextFileLimits(maxEditableSize: maxEditableFileSize, maxLoadableSize: maxLoadableFileSize)
    /// Editor tabs restored when a project opens (the first ones in strip order); more are dropped. Only the active
    /// one is loaded at launch, so this bounds the work of checking that the files still exist.
    static let maxRestoredEditorTabs = 20
    /// Projects whose editor tabs are remembered (`AppSettings.editorOpenTabs`); the oldest is forgotten beyond this.
    /// As many as the recent projects list keeps.
    static let maxRememberedEditorTabProjects = maxRecentProjects
    /// Terminal tabs restored when a project opens (the first ones in strip order); more are dropped. Each is a new
    /// login shell, so this bounds the processes started at launch.
    static let maxRestoredTerminalTabs = 12
    /// Projects whose terminal tabs are remembered (`AppSettings.terminalOpenTabs`); the oldest is forgotten beyond
    /// this. As many as the recent projects list keeps.
    static let maxRememberedTerminalTabProjects = maxRecentProjects
    /// Lines of output a restored terminal tab shows again (FR-TERM-25): the newest ones, per tab. Also the number in
    /// the Restore terminal output footnote.
    static let maxRestoredScrollbackLines = 2000
    /// Bytes of output kept per terminal tab for the next launch (FR-TERM-25), 256 KiB of UTF-8 text: the newest lines
    /// that fit. A saved file larger than this is not read.
    static let maxRestoredScrollbackBytes = 256 * 1024
    /// Smallest code font size (editor and terminal) Settings and View > Smaller accept, in points (smaller values
    /// are clamped to it).
    static let minCodeFontSize: Double = 8
    /// Largest code font size (editor and terminal) Settings and View > Bigger accept, in points (larger values are
    /// clamped to it).
    static let maxCodeFontSize: Double = 36
    /// The range of the editor and terminal font size steppers in Settings.
    static let codeFontSizeRange = minCodeFontSize ... maxCodeFontSize
    /// Step of the editor and terminal font size steppers in Settings, in points.
    static let fontSizeStepperStep: Double = 0.5
    /// Step of View > Bigger / Smaller, in points: whole points, as Xcode and Terminal.app zoom (half points would
    /// take about 20 presses across the range).
    static let codeFontZoomStep: Double = 1
    /// Theme swatches per row in Settings > Appearance (one row of six, Floating Glass spec §2).
    static let themeGridColumns = 6
    /// Most decimals shown for the editor and terminal font sizes in Settings (the steppers move in half points).
    static let fontSizeFractionDigits = 1

    // MARK: Git

    /// Branch rows listed at most; more say "Type to filter N branches" (git spec §2).
    static let branchPopupRows = 200
    /// Characters whose width a truncating branch name keeps beside the pill: the pill goes before the name is crushed.
    static let branchNameMinimumCharacters = 14
    /// The shorter floor a branch name may truncate to beside the operation pill at the scaled text sizes (brief 30
    /// G3).
    static let branchNameCompactMinimumCharacters = 7
    /// Conflicting files shown in the refused card before its list scrolls.
    static let switchConflictRows = 5
    /// Changed lines the hunk discard card shows before it scrolls (HUNKS).
    static let hunkDiscardPreviewRows = 6
    /// Lines of the hint in the commit field; a hint that needs more drops whole.
    static let commitHintLines = 2
    /// A commit summary's soft limits (git spec §6): the counter's denominator and warning tier…
    static let commitSummarySoftLimit = 50
    /// …and the length past which it reads as too long. Neither ever blocks a commit.
    static let commitSummaryHardLimit = 72
    /// Bytes of a failed commit's output shown in the card (git spec §6: 16 KiB); Copy output copies all of it.
    static let hookOutputBytes = 16 * 1024
    /// Lines of that output before its box scrolls (git spec §6)…
    static let hookOutputLines = 8
    /// …and the fewest it keeps in a short window.
    static let hookOutputMinimumLines = 2
    /// Fewer characters of a Changes row's path than this say nothing: the path drops whole (`GitChangeRowFit`).
    static let changeRowPathMinimumCharacters = 6

    // MARK: Search

    /// Quick Open rows shown (and results asked from the index) per query: Xcode's Open Quickly shows a similar
    /// screenful; more would only scroll past results the next keystroke reorders anyway.
    static let quickOpenMaxRows = 50
    /// Search Everywhere: rows listed per kind (actions, settings) for a query, and per kind in the All tab, where the
    /// kinds share one list (the Files tab keeps `quickOpenMaxRows`).
    static let searchEverywhereMaxRowsPerKind = 50
    /// Search Everywhere's All tab: rows of each kind before the next kind's header, so all three kinds fit in the
    /// card's visible rows (the kind's own tab lists more).
    static let searchEverywhereAllTabRowsPerKind = 4
    /// Actions run this app session that Search Everywhere lists first for an empty query (most recent first).
    static let searchEverywhereRecentActions = 10
    /// Search Everywhere (UX2-31): an action or setting matches only when at most this many of its matched runs start
    /// inside a word. "chg" still finds "Changes" (one), "view" no longer finds "Move Line Down" (three).
    static let searchEverywhereMaxMidWordRuns = 1
    /// How many newer files searches one Return waits for before it runs the selected row anyway (AUDIT3 SE12).
    static let searchEverywhereConfirmWaits = 8
    /// Matching lines Find in Files keeps per search; beyond it the sidebar shows "Showing first N results".
    static let findInFilesResultLimit = 2000
    /// Characters of a long result line kept before its first match (the rest of the head is replaced by "…").
    static let findSnippetLeadingCharacters = 24
    /// Characters of a result line shown at most (the tail beyond it is cut).
    static let findSnippetMaxCharacters = 160
    /// Lines read above and below the match for the Find in Files popup's preview, at most. The preview shows as many
    /// whole lines of this excerpt as its height fits (`FindPreviewWindow`), so this only bounds a very tall pane.
    static let findPreviewMaxContextLines = 40

    // MARK: Menus

    /// Characters a disabled reason line under a context menu item may have (Send to Coordinator…'s, G9): a menu is as
    /// wide as its longest line, and a longer line made the terminal tab's menu screen-wide with the line cut in the
    /// middle. Longer reasons keep their full text as the item's help.
    static let handoffMenuLineMaxCharacters = 60
}
