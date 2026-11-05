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
    /// An editor tab chip: a Swift file.
    static let tabSwiftFile = "swift"
    /// An editor tab chip: a text, Markdown or configuration file.
    static let tabTextFile = "doc.text"
    /// An editor tab chip: any other file.
    static let tabOtherFile = "doc"
    /// The breadcrumb's separator.
    static let crumbSeparator = "chevron.compact.right"
}
