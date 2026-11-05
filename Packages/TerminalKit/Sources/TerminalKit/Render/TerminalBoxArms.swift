/// The four arms of a box-drawing line character, each running from a cell edge to the cell's centre.
struct TerminalBoxArms: Sendable, Equatable {
    var up: TerminalBoxLineWeight
    var right: TerminalBoxLineWeight
    var down: TerminalBoxLineWeight
    var left: TerminalBoxLineWeight

    /// Four table codes in the order up, right, down, left (see `TerminalBoxLineWeight(code:)`).
    init?(code: Substring) {
        let weights = code.compactMap(TerminalBoxLineWeight.init(code:))
        guard code.count == TerminalBoxLayout.armCount, weights.count == TerminalBoxLayout.armCount else {
            return nil
        }
        up = weights[0]
        right = weights[1]
        down = weights[2]
        left = weights[3]
    }

    subscript(direction: TerminalBoxDirection) -> TerminalBoxLineWeight {
        switch direction {
        case .up: up
        case .right: right
        case .down: down
        case .left: left
        }
    }
}
