/// Input conveniences of a terminal view that the App chooses (Settings → Shell → Behaviour). Both engines read it at
/// the moment it matters (a Shift-Return key-down, the end of a mouse selection, a ⌘V), so a Settings change applies
/// to open tabs at once. All are off here, the engines' plain behaviour; the App's defaults live in its settings.
public struct TerminalInputBehavior: Sendable, Equatable {
    /// Shift-Return sends a new line instead of the plain Return the engine would send: ESC CR
    /// (`TerminalShiftReturn.newlineBytes`), which Claude Code reads as "new line in the prompt", or ⌃J while Codex has
    /// the foreground (`codexNewlineBytes`, CODEXNL).
    public var shiftReturnSendsNewline: Bool
    /// Finishing a mouse selection (release after a drag, a double or triple click, a Shift-click) copies the selected
    /// text to the pasteboard, exactly as Copy does. Select All from the keyboard does not.
    public var copiesOnSelect: Bool
    /// ⌘V with only an image on the pasteboard (step 50 A8): sends ⌃V when Claude Code or Codex runs in the tab's
    /// foreground (the agent reads the image from the pasteboard itself), else shows a short hint. Off: such a paste
    /// does nothing, as before.
    public var pastesImagesIntoAgents: Bool
    /// A plain left click (no modifier, no drag, released on the pressed cell) on a printed image path whose file was
    /// found opens it (IMAGECLICK, FR-TERM-100), even while the program reports the mouse; hovering such a path
    /// underlines it with the pointing hand. Off: only ⌘-click opens it (G11).
    public var opensImagePathsOnClick: Bool
    /// The same for a printed path of an existing folder, which opens in Finder (FOLDERLINK, FR-TERM-107). Off: only
    /// ⌘-click opens it.
    public var opensFolderPathsOnClick: Bool

    public init(
        shiftReturnSendsNewline: Bool = false, copiesOnSelect: Bool = false, pastesImagesIntoAgents: Bool = false,
        opensImagePathsOnClick: Bool = false, opensFolderPathsOnClick: Bool = false
    ) {
        self.shiftReturnSendsNewline = shiftReturnSendsNewline
        self.copiesOnSelect = copiesOnSelect
        self.pastesImagesIntoAgents = pastesImagesIntoAgents
        self.opensImagePathsOnClick = opensImagePathsOnClick
        self.opensFolderPathsOnClick = opensFolderPathsOnClick
    }
}
