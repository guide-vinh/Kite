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
}
