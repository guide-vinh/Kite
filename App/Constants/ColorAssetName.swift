/// Names of the colors in `Assets.xcassets` (identifiers, not user-facing text). The one place that spells them;
/// views use `Palette`, never these names.
enum ColorAssetName: String, Sendable, CaseIterable {
    case statusAddedText = "StatusAddedText"
    case statusDeletedText = "StatusDeletedText"
    case statusRenamedText = "StatusRenamedText"
    case statusCopiedText = "StatusCopiedText"
    case statusTypeChangedText = "StatusTypeChangedText"
    case statusUntrackedText = "StatusUntrackedText"
    case statusConflictedBadge = "StatusConflictedBadge"
    case statusConflictedText = "StatusConflictedText"
    /// The Modified (M) status letter on the glass (spec §15 Q5; no badge fill).
    case statusModifiedText = "StatusModifiedText"
    case errorBannerBackground = "ErrorBannerBackground"
    case errorBannerBorder = "ErrorBannerBorder"
    /// The terminal's fallback-environment notice.
    case noticeBackground = "NoticeBackground"
    /// The dot before a running terminal tab's title (a green dark enough for 3:1 on the bars in light mode).
    case runningIndicator = "RunningIndicator"
    /// Secondary text: `secondaryLabelColor` is 3.95:1 on white in light mode on macOS 27, below WCAG 4.5:1.
    case secondaryLabel = "SecondaryLabel"
    /// The Kite accent; also the app's global accent (`project.yml`). Kite Sky blue (asset values). Not a text
    /// fill colour: white on the dark accent is 2.6:1 (selections and buttons use `selectionFill`).
    case accentColor = "AccentColor"
    /// Fill of the prominent (primary) button: the design's SelectionFill solid. White on the dark
    /// accent is below 4.5:1, so the button cannot use the accent itself.
    case primaryButtonFill = "PrimaryButtonFill"
    /// The 1 pt vertical guide per ancestor level in the file tree (non-text decoration).
    case treeIndentGuide = "TreeIndentGuide"

    // MARK: Kite Sky surfaces and text (round 4, direction B)

    /// Primary text (ink navy / pale sky).
    case label = "Label"
    /// Hairlines and pane dividers.
    case separator = "Separator"
    /// The tint layer over the sidebar material (`Palette.sidebarTintOpacity`).
    case sidebarTint = "SidebarTint"
    /// Main area (warm white / night).
    case contentBackground = "ContentBackground"
    /// Cards (Get Info) and raised rows.
    case cardBackground = "CardBackground"
    /// The terminal tab strip.
    case tabStripBackground = "TabStripBackground"
    /// Focused row selection (white text 4.5:1 or more).
    case selectionFill = "SelectionFill"
    /// Row selection while the list is not focused (1.6:1 or more against the sidebar; label text on it).
    case selectionUnfocused = "SelectionUnfocused"
    /// The accent used as text (branch name).
    case accentText = "AccentText"
    /// Soft accent fill (branch chip, hover).
    case accentSoft = "AccentSoft"
    /// Sun amber fill: Modified badge, ↑↓ chip, merge/rebase banner.
    case sunFill = "SunFill"
    /// Sun amber text: Modified letter, ↑↓ chip, merge/rebase banner, "Folder not found".
    case sunText = "SunText"
    /// The merge/rebase banner's 1 pt stroke.
    case sunStroke = "SunStroke"
    /// Top of the Welcome brand column gradient.
    case heroTop = "HeroTop"
    /// Bottom of the Welcome brand column gradient.
    case heroBottom = "HeroBottom"

    // MARK: Floating Glass (`docs/design/floating-glass/spec.md` §10; `docs/design/themes/shell.py`)

    /// The shell's flat colour (Reduce Transparency, or the Transparency setting off): the effective (flattened)
    /// sidebar; High Contrast: `SidebarTint`.
    case shellBackground = "ShellBackground"
    /// The sky at the top of the shell: a gradient from this colour to clear (High Contrast: `ShellBackground`).
    case shellGlow = "ShellGlow"
    /// The floating panels' 1 pt inner border (and a pressed chip's).
    case panelStroke = "PanelStroke"
    /// The floating panels' ambient shadow (alpha in the token; non-text decoration; 0 in High Contrast).
    case panelShadow = "PanelShadow"
    /// The tight contact shadow of panels, chips and popovers.
    case chipShadow = "ChipShadow"
    /// A raised chip's 1 pt inner highlight.
    case chipHighlight = "ChipHighlight"
    /// The popovers' ambient shadow (level 3).
    case overlayShadow = "OverlayShadow"
    /// The hover plate on the glass.
    case hoverFill = "HoverFill"
    /// The pressed plate on the glass (also the unfocused selection chip and the active rail plate).
    case pressedFill = "PressedFill"
    /// The dimming behind the search popups.
    case scrim = "Scrim"
    /// A raised chip's fill.
    case chipFill = "ChipFill"

    // MARK: Editor (ADR 0029; read by `EditorPaletteMapping`, decoupled from the terminal's ANSI slots)

    /// Editor syntax roles: each ≥ 4.5:1 (High Contrast 7:1) on the editor background, the current-line band and the
    /// editor selection (`EditorContrastPairs`).
    case syntaxKeyword = "SyntaxKeyword"
    case syntaxString = "SyntaxString"
    case syntaxType = "SyntaxType"
    case syntaxFunction = "SyntaxFunction"
    case syntaxNumber = "SyntaxNumber"
    /// Comments: a muted ink in the theme tint's hue, distinct from the code text.
    case syntaxComment = "SyntaxComment"
    /// The editor's text selection: the theme accent at an alpha that keeps every editor text colour readable on it.
    case editorSelection = "EditorSelection"

    // MARK: Git (spec `docs/design/git/spec.md` §9; `docs/design/themes/git.py`)

    /// A diff's added line, and the changed words inside it.
    case diffAddedBackground = "DiffAddedBackground"
    case diffAddedEmphasis = "DiffAddedEmphasis"
    /// A diff's removed line, and the changed words inside it.
    case diffRemovedBackground = "DiffRemovedBackground"
    case diffRemovedEmphasis = "DiffRemovedEmphasis"
    /// A diff's stats and signs.
    case diffAddedText = "DiffAddedText"
    case diffRemovedText = "DiffRemovedText"
    /// A diff line's 3 pt gutter bar.
    case diffGutterAdded = "DiffGutterAdded"
    case diffGutterRemoved = "DiffGutterRemoved"
    /// A hunk header.
    case diffHunkBackground = "DiffHunkBackground"
    case diffHunkText = "DiffHunkText"
    /// A conflicted file's rows (UX2-42): the `<<<<<<<` / `=======` / `>>>>>>>` lines, our side and their side, each
    /// with its gutter bar.
    case diffConflictMarkerBackground = "DiffConflictMarkerBackground"
    case diffConflictOursBackground = "DiffConflictOursBackground"
    case diffConflictTheirsBackground = "DiffConflictTheirsBackground"
    case diffGutterConflictMarker = "DiffGutterConflictMarker"
    case diffGutterOurs = "DiffGutterOurs"
    case diffGutterTheirs = "DiffGutterTheirs"
    /// The commit message field, and its counter past 50 and past 72 characters.
    case commitFieldBackground = "CommitFieldBackground"
    case commitLengthWarn = "CommitLengthWarn"
    case commitLengthOver = "CommitLengthOver"

    // MARK: Project rail (brief 28; `docs/design/themes/rail.py`). The rail sits on the glass: its plates are

    // `HoverFill` / `PressedFill` (Floating Glass piece C).

    /// The uncommitted-changes dot.
    case railDirty = "RailDirty"
    /// The Claude-running disc.
    case claudeBadge = "ClaudeBadge"
    /// The avatar fills: the spec values in every theme, darker in High Contrast (white initials 7:1); one value for
    /// light and dark.
    case railAvatarSky = "RailAvatarSky"
    case railAvatarFern = "RailAvatarFern"
    case railAvatarPaper = "RailAvatarPaper"
    case railAvatarDusk = "RailAvatarDusk"
    case railAvatarViolet = "RailAvatarViolet"
    case railAvatarTeal = "RailAvatarTeal"
    case railAvatarGraphite = "RailAvatarGraphite"

    // MARK: Terminal theme (Kite Sky / Kite Night; read by `KiteTheme.terminalTheme(for:)`)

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

    /// The theme-independent colours: one root colorset shared by every theme (a theme may override one inside its
    /// namespace, ADR 0024). Every other case is themed: it exists only as `"<ThemeID.assetNamespace>/<rawValue>"`
    /// (plus the root `AccentColor`, the app's global accent).
    static let themeIndependent: Set<ColorAssetName> = [
        .statusAddedText, .statusDeletedText, .statusRenamedText, .statusCopiedText, .statusTypeChangedText,
        .statusUntrackedText, .statusConflictedBadge, .statusConflictedText, .statusModifiedText,
        .errorBannerBackground, .errorBannerBorder, .noticeBackground, .runningIndicator,
    ]

    /// Whether each theme has its own value (`Themes/<namespace>/`) rather than the shared root colorset.
    var isThemed: Bool {
        !Self.themeIndependent.contains(self)
    }

    /// The 16 ANSI slots in ANSI order (0 black … 15 bright white).
    static let terminalANSI: [ColorAssetName] = [
        .terminalANSI00, .terminalANSI01, .terminalANSI02, .terminalANSI03,
        .terminalANSI04, .terminalANSI05, .terminalANSI06, .terminalANSI07,
        .terminalANSI08, .terminalANSI09, .terminalANSI10, .terminalANSI11,
        .terminalANSI12, .terminalANSI13, .terminalANSI14, .terminalANSI15,
    ]
}
