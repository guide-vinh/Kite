/// SF Symbols of the Floating Glass chips, breadcrumb and sidebar header (`docs/design/floating-glass/spec.md` §7).
extension SymbolName {
    /// Navigator: Files (not selected).
    static let navigatorFiles = "folder"
    /// Navigator: Files (selected).
    static let navigatorFilesSelected = "folder.fill"
    /// Navigator: Changes (selected or not; there is no fill variant).
    static let navigatorChanges = "arrow.triangle.branch"
    /// The sidebar header's line when the folder is not a git repository.
    static let branchLineNotARepository = "folder"
    /// The breadcrumb's separator.
    static let crumbSeparator = "chevron.compact.right"
    /// The terminal strip's overflow button (before the hidden-tab count): tabs hidden on the right ("»N").
    static let terminalOverflow = "chevron.right.2"
    /// The overflow button for the tabs hidden on the left ("«N").
    static let terminalOverflowLeading = "chevron.left.2"
    /// The one overflow button for both sides ("‹L›R"): before the left count.
    static let terminalOverflowBothLeading = "chevron.left"
    /// The one overflow button for both sides: before the right count.
    static let terminalOverflowBothTrailing = "chevron.right"
}
