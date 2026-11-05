import Foundation

/// A cursor carried through reflow (brief T13 items 7 and 8): its grid row and column before, and whether a wrap was
/// pending (then it stands for column + 1 of its logical line).
struct ReflowTarget: Sendable, Equatable {
    var row: Int
    var column: Int
    var isWrapPending: Bool
    /// True when the blanks before the target are kept from trimming (a cursor). False for `oldGridTop`, which only
    /// marks where the old grid's top row starts.
    var keepsBlanks = true

    /// The first cell of the old grid's top row (fix round 2: a screen that was not full keeps its top row).
    static let oldGridTop = ReflowTarget(
        position: TerminalCursorPosition(row: 0, column: 0),
        isWrapPending: false,
        keepsBlanks: false
    )

    init(position: TerminalCursorPosition, isWrapPending: Bool, keepsBlanks: Bool = true) {
        row = position.row
        column = position.column
        self.isWrapPending = isWrapPending
        self.keepsBlanks = keepsBlanks
    }

    init(_ saved: TerminalSavedCursor) {
        self.init(position: saved.position, isWrapPending: saved.isWrapPending)
    }
}
