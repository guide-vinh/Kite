/// How much of a terminal tab the user can see when its bell rings (spec Q10).
///
/// The App resolves it (`TerminalTabsViewModel.bellVisibility(of:)`): the terminal panel shown and the project window
/// on screen give `.inView` for the selected tab and `.stripVisible` for the others; otherwise `.hidden`.
public enum TerminalBellVisibility: Sendable, Equatable {
    /// The tab is the selected one in a panel that is on screen.
    case inView
    /// The tab strip is on screen, but another tab is selected.
    case stripVisible
    /// The tab strip is not on screen (panel hidden, or the window fully covered or minimised).
    case hidden
}
