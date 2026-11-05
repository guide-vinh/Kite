/// The pixel rects of a box-drawing line character (TE-REN-03): each arm is a rect from its cell edge to where it
/// meets the others at the centre; a double arm is two light rects. Where each arm stops follows from its
/// neighbours, so corners close, T-junctions and crossings of double lines keep their gaps, and every arm reaches
/// its edge, which is where the neighbouring cell's arm begins.
struct TerminalBoxLineGeometry: Sendable {
    /// The arms around one arm: perpendicular on its lower and upper side, and straight across the centre.
    private typealias Neighbours = (
        lower: TerminalBoxLineWeight, upper: TerminalBoxLineWeight, opposite: TerminalBoxLineWeight
    )

    /// The horizontal axis (cell width).
    let x: TerminalBoxAxis
    /// The vertical axis (cell height).
    let y: TerminalBoxAxis

    func rects(for arms: TerminalBoxArms) -> [TerminalBoxPixelRect] {
        TerminalBoxDirection.allCases.flatMap { rects(of: $0, arms: arms) }
    }

    private func rects(of direction: TerminalBoxDirection, arms: TerminalBoxArms) -> [TerminalBoxPixelRect] {
        let weight = arms[direction]
        guard weight != .none else {
            return []
        }
        let along = direction.isHorizontal ? x : y
        let across = direction.isHorizontal ? y : x
        let neighbours: Neighbours = (
            lower: arms[direction.lowerSide], upper: arms[direction.upperSide], opposite: arms[direction.opposite]
        )
        let pieces: [(across: TerminalBoxBand, end: TerminalBoxBand)] = if weight == .double {
            [true, false].map { isLower in
                (across.doubleLine(isLowerSide: isLower), doubleEnd(isLowerSide: isLower, neighbours, along))
            }
        } else {
            [(across.band(thickness: across.thickness(weight)), singleEnd(weight, neighbours, along))]
        }
        return pieces.map { piece in
            let start = direction.isTowardLower ? 0 : piece.end.lower
            let end = direction.isTowardLower ? piece.end.upper : along.length
            return direction.isHorizontal
                ? TerminalBoxPixelRect(minX: start, minY: piece.across.lower, maxX: end, maxY: piece.across.upper)
                : TerminalBoxPixelRect(minX: piece.across.lower, minY: start, maxX: piece.across.upper, maxY: end)
        }
    }

    /// A light or heavy arm: through to the opposite arm across a double line, onto the near line of a double line
    /// that continues on both sides, round the far line of a double corner, else over the widest perpendicular line.
    private func singleEnd(
        _ weight: TerminalBoxLineWeight, _ neighbours: Neighbours, _ along: TerminalBoxAxis
    ) -> TerminalBoxBand {
        let perpendicular = [neighbours.lower, neighbours.upper].filter { $0 != .none }
        if perpendicular.contains(.double) {
            if neighbours.opposite != .none {
                return along.meeting
            }
            return perpendicular.count == 2 ? along.doubleInner : along.doubleOuter
        }
        let widest = perpendicular.map(along.thickness).max() ?? along.thickness(weight)
        return along.band(thickness: widest)
    }

    /// One line of a double arm: an inner corner onto the perpendicular arm on its side, straight through to the
    /// opposite arm, or an outer corner round the perpendicular arm on the other side.
    private func doubleEnd(isLowerSide: Bool, _ neighbours: Neighbours, _ along: TerminalBoxAxis) -> TerminalBoxBand {
        let sameSide = isLowerSide ? neighbours.lower : neighbours.upper
        let otherSide = isLowerSide ? neighbours.upper : neighbours.lower
        switch sameSide {
        case .double:
            return along.doubleInner
        case .light, .heavy:
            return along.band(thickness: along.thickness(sameSide))
        case .none:
            break
        }
        if neighbours.opposite != .none {
            return along.meeting
        }
        switch otherSide {
        case .none: return along.meeting
        case .double: return along.doubleOuter
        case .light, .heavy: return along.band(thickness: along.thickness(otherSide))
        }
    }
}
