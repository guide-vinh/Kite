/// The tooltips of the list rows outside the strips (UX1-15, the rule of `HoverTooltip`): the file tree, Quick Open,
/// the branch popup and Command History. Each row's tooltip used to repeat its visible text on every row; now it
/// shows only while that text is cut, or when it says more than the row (a multi-line command). Pure.
enum ListRowTooltip {
    /// A tree row: its name, only while the name is truncated.
    static func treeRow(name: String, isNameTruncated: Bool) -> String? {
        HoverTooltip.text(name, shown: name, isTruncated: isNameTruncated)
    }

    /// A Quick Open row: the relative path, only while the name or the folder is cut (the two on screen are the
    /// path, so it adds nothing otherwise).
    static func quickOpenRow(_ row: QuickOpenRow, isNameTruncated: Bool, isFolderTruncated: Bool) -> String? {
        HoverTooltip.text(
            row.relativePath, addsInformation: false, isTruncated: isNameTruncated || isFolderTruncated
        )
    }

    /// A branch row: the branch name, only while it is truncated.
    static func branchRow(name: String, isNameTruncated: Bool) -> String? {
        HoverTooltip.text(name, shown: name, isTruncated: isNameTruncated)
    }

    /// A Command History row: the whole command when the row shows it cut or on one line instead of several.
    static func commandHistoryRow(command: String, shown: String, isTruncated: Bool) -> String? {
        HoverTooltip.text(command, shown: shown, isTruncated: isTruncated)
    }
}
