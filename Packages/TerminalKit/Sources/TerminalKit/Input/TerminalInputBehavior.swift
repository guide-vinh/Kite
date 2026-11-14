/// Input conveniences of a terminal view that the App chooses (Settings → Terminal → Behaviour). Both engines read it
/// at the moment it matters (a Shift-Return key-down, the end of a mouse selection), so a Settings change applies to
/// open tabs at once. Both are off here, the engines' plain behaviour; the App's defaults live in its settings.
public struct TerminalInputBehavior: Sendable, Equatable {
    /// Shift-Return sends ESC CR (`TerminalShiftReturn.newlineBytes`), the sequence Claude Code reads as "new line in
    /// the prompt", instead of the plain Return the engine would send.
    public var shiftReturnSendsNewline: Bool
    /// Finishing a mouse selection (release after a drag, a double or triple click, a Shift-click) copies the selected
    /// text to the pasteboard, exactly as Copy does. Select All from the keyboard does not.
    public var copiesOnSelect: Bool

    public init(shiftReturnSendsNewline: Bool = false, copiesOnSelect: Bool = false) {
        self.shiftReturnSendsNewline = shiftReturnSendsNewline
        self.copiesOnSelect = copiesOnSelect
    }
}
