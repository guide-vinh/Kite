/// ⌥↓ / ⌥↑: the hunk header row to go to. `hunkRows` is ascending; `current` is the row navigation starts from. There
/// is
/// no wrap-around: past the last hunk the answer is `nil`.
public enum DiffHunkNavigator {
    public enum Direction: Sendable, Equatable {
        case next
        case previous
    }

    public static func target(hunkRows: [Int], from current: Int, direction: Direction) -> Int? {
        switch direction {
        case .next: hunkRows.first { $0 > current }
        case .previous: hunkRows.last { $0 < current }
        }
    }

    /// The index (in `hunkRows`) of the hunk `row` belongs to: the last header at or above it, else the first hunk
    /// (a row above every header). `nil` without hunks.
    public static func hunk(containing row: Int, hunkRows: [Int]) -> Int? {
        guard !hunkRows.isEmpty else {
            return nil
        }
        return hunkRows.lastIndex { $0 <= row } ?? 0
    }
}
