/// One axis of a cell in whole device pixels, with the bands (pixel ranges across the axis) where box-drawing lines
/// lie. Every cell of a grid has the same axes, so a line ends exactly where its neighbour's begins (TE-REN-03).
///
/// A band's `lower` is where an arm coming from the far edge (right or down) starts, and its `upper` is where an arm
/// coming from the near edge (left or up) stops; a band may be "reversed" (`lower > upper`) to stop arms short of
/// the centre.
struct TerminalBoxAxis: Sendable, Equatable {
    typealias Band = TerminalBoxBand

    /// Length of the axis in device pixels.
    let length: Int
    /// Thickness of a light line in device pixels.
    let light: Int

    var centre: Int {
        length / 2
    }

    /// A line of `thickness` pixels centred on the axis.
    func band(thickness: Int) -> Band {
        let lower = centre - thickness / 2
        return Band(lower: lower, upper: lower + thickness)
    }

    /// The empty band at the centre: two opposite arms meet there.
    var meeting: Band {
        Band(lower: centre, upper: centre)
    }

    /// Both lines of a double line and the gap between them.
    var doubleOuter: Band {
        band(thickness: light * TerminalBoxLayout.doubleLightMultiple)
    }

    /// Reversed: an arm stops on the near line of a double line, short of its gap.
    var doubleInner: Band {
        let outer = doubleOuter
        return Band(lower: outer.upper - light, upper: outer.lower + light)
    }

    /// The near (`isLowerSide`: left or top) or far line of a double line.
    func doubleLine(isLowerSide: Bool) -> Band {
        let outer = doubleOuter
        return isLowerSide
            ? Band(lower: outer.lower, upper: outer.lower + light)
            : Band(lower: outer.upper - light, upper: outer.upper)
    }

    /// Thickness in pixels of a single (light or heavy) line of `weight`.
    func thickness(_ weight: TerminalBoxLineWeight) -> Int {
        switch weight {
        case .none: 0
        case .light: light
        case .heavy: light * TerminalBoxLayout.heavyLightMultiple
        case .double: light * TerminalBoxLayout.doubleLightMultiple
        }
    }
}
