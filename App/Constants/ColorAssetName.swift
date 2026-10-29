/// Names of the colors in `Assets.xcassets` (identifiers, not user-facing text). The one place that spells them;
/// views use `Palette`, never these names.
enum ColorAssetName: String, Sendable, CaseIterable {
    case statusModifiedBadge = "StatusModifiedBadge"
    case statusModifiedText = "StatusModifiedText"
    case statusAddedBadge = "StatusAddedBadge"
    case statusAddedText = "StatusAddedText"
    case statusDeletedBadge = "StatusDeletedBadge"
    case statusDeletedText = "StatusDeletedText"
    case statusRenamedBadge = "StatusRenamedBadge"
    case statusRenamedText = "StatusRenamedText"
    case statusCopiedBadge = "StatusCopiedBadge"
    case statusCopiedText = "StatusCopiedText"
    case statusTypeChangedBadge = "StatusTypeChangedBadge"
    case statusTypeChangedText = "StatusTypeChangedText"
    case statusUntrackedBadge = "StatusUntrackedBadge"
    case statusUntrackedText = "StatusUntrackedText"
    case statusConflictedBadge = "StatusConflictedBadge"
    case statusConflictedText = "StatusConflictedText"
    /// Badge fill on a selected (accent-filled) row.
    case statusBadgeOnSelection = "StatusBadgeOnSelection"
    case errorBannerBackground = "ErrorBannerBackground"
    case errorBannerBorder = "ErrorBannerBorder"
    /// The terminal's fallback-environment notice.
    case noticeBackground = "NoticeBackground"
    case gitOperationBannerBackground = "GitOperationBannerBackground"
    case gitOperationBannerBorder = "GitOperationBannerBorder"
    /// Text and icon of the merge/rebase banner.
    case gitOperationText = "GitOperationText"
    /// The dot before a running terminal tab's title (a green dark enough for 3:1 on the bars in light mode).
    case runningIndicator = "RunningIndicator"
    /// Secondary text: `secondaryLabelColor` is 3.95:1 on white in light mode on macOS 27, below WCAG 4.5:1.
    case secondaryLabel = "SecondaryLabel"
    /// The Kite accent; also the app's global accent (`project.yml`). Light #1877D2; dark #399EEF (the design's
    /// #4AA6F0 darkened minimally, same hue, so white on the native selection derived from it reaches 4.5:1).
    case accentColor = "AccentColor"
    /// Fill of the prominent (primary) button: the design's KiteSelection (#1877D2 / #1F6CC0). White on the dark
    /// accent is below 4.5:1, so the button cannot use the accent itself.
    case primaryButtonFill = "PrimaryButtonFill"
    /// The 1 pt vertical guide per ancestor level in the file tree (non-text decoration).
    case treeIndentGuide = "TreeIndentGuide"

    // MARK: Terminal theme (Kite Light / Kite Dark; read by `KiteTheme.terminalTheme(for:)`)

    case terminalForeground = "TerminalForeground"
    /// Also the surface around the terminal view and the active tab.
    case terminalBackground = "TerminalBackground"
    case terminalCursor = "TerminalCursor"
    case terminalSelection = "TerminalSelection"
    case terminalANSI00 = "TerminalANSI00"
    case terminalANSI01 = "TerminalANSI01"
    case terminalANSI02 = "TerminalANSI02"
    case terminalANSI03 = "TerminalANSI03"
    case terminalANSI04 = "TerminalANSI04"
    case terminalANSI05 = "TerminalANSI05"
    case terminalANSI06 = "TerminalANSI06"
    case terminalANSI07 = "TerminalANSI07"
    case terminalANSI08 = "TerminalANSI08"
    case terminalANSI09 = "TerminalANSI09"
    case terminalANSI10 = "TerminalANSI10"
    case terminalANSI11 = "TerminalANSI11"
    case terminalANSI12 = "TerminalANSI12"
    case terminalANSI13 = "TerminalANSI13"
    case terminalANSI14 = "TerminalANSI14"
    case terminalANSI15 = "TerminalANSI15"

    /// The 16 ANSI slots in ANSI order (0 black … 15 bright white).
    static let terminalANSI: [ColorAssetName] = [
        .terminalANSI00, .terminalANSI01, .terminalANSI02, .terminalANSI03,
        .terminalANSI04, .terminalANSI05, .terminalANSI06, .terminalANSI07,
        .terminalANSI08, .terminalANSI09, .terminalANSI10, .terminalANSI11,
        .terminalANSI12, .terminalANSI13, .terminalANSI14, .terminalANSI15,
    ]
}
