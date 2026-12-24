/// What a look through the Files tree saw, for a name that was not among the rows. Only a look that saw every row with
/// its name says that the tree has no such row.
public struct TreeSight: Sendable, Equatable {
    private let rows: Int
    private let visible: Int
    private let canScroll: Bool
    private let unnamed: Int
    private let rowsAfter: Int

    /// `canScroll`: the scroll bar and its value could be read; `unnamed`: the rows that never had a name;
    /// `rowsAfter`: the number of rows at the end of the look.
    public init(rows: Int, visible: Int, canScroll: Bool, unnamed: Int, rowsAfter: Int) {
        self.rows = rows
        self.visible = visible
        self.canScroll = canScroll
        self.unnamed = unnamed
        self.rowsAfter = rowsAfter
    }

    /// Why the name may still be in the tree; `nil` when it is not there.
    public var doubt: String? {
        if rows > visible, visible == 0 || !canScroll {
            return "\(rows - visible) of \(rows) rows are not visible and the tree could not be scrolled"
        }
        if unnamed > 0 {
            return "\(unnamed) visible rows had no name"
        }
        if rowsAfter != rows {
            return "the tree went from \(rows) to \(rowsAfter) rows during the look"
        }
        return nil
    }
}
