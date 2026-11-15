/// The project quick switcher's own size (project switcher tokens); everything else is the popup family's.
extension Layout {
    /// A two-line row: the project's avatar, its name over its path (render 05).
    static let projectSwitcherRowHeight: ScalableLength = 44
    /// The list's bottom fade (UX2-19): a row the footer cuts fades out instead of ending in a hard half line. As tall
    /// as the list's 8 pt bottom inset plus the last row's empty margin under its path line, so a list that fits fades
    /// only empty space.
    static let projectSwitcherListFadeHeight: ScalableLength = 12
}
