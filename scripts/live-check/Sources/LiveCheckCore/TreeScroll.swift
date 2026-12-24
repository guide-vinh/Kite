/// Where the scroll bar goes (0 top, 1 bottom) so that every row of a list is visible at one stop.
public enum TreeScroll {
    /// Rows seen at two neighbouring stops: the first and the last visible row may be cut.
    static let overlap = 2

    /// From the top down; none when every row is visible already. All rows have the same height.
    public static func stops(rows: Int, visible: Int) -> [Double] {
        let hidden = rows - visible
        guard visible > 0, hidden > 0 else { return [] }
        let page = max(visible - overlap, 1)
        return stride(from: 0, to: hidden, by: page).map { Double($0) / Double(hidden) } + [1]
    }
}
