/// SF Symbols of the Floating Glass chips, breadcrumb and sidebar header (`docs/design/floating-glass/spec.md` §7).
extension SymbolName {
    /// Navigator: Files (not selected).
    static let navigatorFiles = "folder"
    /// Navigator: Files (selected).
    static let navigatorFilesSelected = "folder.fill"
    /// Navigator: Changes (selected or not; there is no fill variant).
    static let navigatorChanges = "arrow.triangle.branch"
    /// Navigator: Run (not selected, step 47).
    static let navigatorRun = "play"
    /// Navigator: Run (selected).
    static let navigatorRunSelected = "play.fill"
    /// The Sessions chip (G3 prototype): the agents' stacked windows.
    static let navigatorSessions = "rectangle.stack"
    /// The selected Sessions chip.
    static let navigatorSessionsSelected = "rectangle.stack.fill"
    /// The sidebar header's line when the folder is not a git repository.
    static let branchLineNotARepository = "folder"
    /// The breadcrumb's separator.
    static let crumbSeparator = "chevron.compact.right"
    /// The terminal strip's overflow button (before the hidden-tab count): tabs hidden on the right, or on both sides
    /// when one button lists both ("»N").
    static let terminalOverflow = "chevron.right.2"
    /// The overflow button for the tabs hidden on the left ("«N").
    static let terminalOverflowLeading = "chevron.left.2"
    /// The chevron after the New AI Session sparkle that opens its agent menu (step 50 A2).
    static let terminalAgentMenu = "chevron.down"
}
