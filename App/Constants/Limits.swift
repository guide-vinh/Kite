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

    // MARK: Search

    /// Quick Open rows shown (and results asked from the index) per query: Xcode's Open Quickly shows a similar
    /// screenful; more would only scroll past results the next keystroke reorders anyway.
    static let quickOpenMaxRows = 50
    /// Matching lines Find in Files keeps per search; beyond it the sidebar shows "Showing first N results".
    static let findInFilesResultLimit = 2000
    /// Characters of a long result line kept before its first match (the rest of the head is replaced by "…").
    static let findSnippetLeadingCharacters = 24
    /// Characters of a result line shown at most (the tail beyond it is cut).
    static let findSnippetMaxCharacters = 160
}
