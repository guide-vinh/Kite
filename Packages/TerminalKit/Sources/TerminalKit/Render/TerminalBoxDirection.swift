/// The direction of one arm of a box-drawing line, from the cell's centre toward an edge.
enum TerminalBoxDirection: CaseIterable, Sendable {
    case up
    case right
    case down
    case left

    var isHorizontal: Bool {
        self == .left || self == .right
    }

    /// The arm runs toward the top or left edge (lower coordinates).
    var isTowardLower: Bool {
        self == .up || self == .left
    }

    var opposite: Self {
        switch self {
        case .up: .down
        case .right: .left
        case .down: .up
        case .left: .right
        }
    }

    /// The perpendicular arm on the lower-coordinate side of this arm (up for a horizontal arm, left for a
    /// vertical one).
    var lowerSide: Self {
        isHorizontal ? .up : .left
    }

    /// The perpendicular arm on the higher-coordinate side (down for a horizontal arm, right for a vertical one).
    var upperSide: Self {
        isHorizontal ? .down : .right
    }
}
