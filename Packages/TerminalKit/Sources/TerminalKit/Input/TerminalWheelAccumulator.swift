import CoreGraphics

/// Turns wheel and trackpad deltas into whole lines (brief T11 B, TE-IN-08), keeping the fraction for the next
/// event: precise (trackpad) deltas are points and count one line per cell height; line deltas (a mouse wheel) are
/// steps and count `TerminalMouseConstants.linesPerWheelNotch` lines each. A change of direction drops the fraction.
struct TerminalWheelAccumulator: Sendable, Equatable {
    private(set) var pending: CGFloat = 0

    /// Adds `delta` (positive = up or left) and returns the whole lines to scroll now (same sign).
    mutating func lines(for delta: CGFloat, isPrecise: Bool, cellSize: CGFloat) -> Int {
        guard delta != 0, cellSize > 0 else {
            return 0
        }
        let amount = isPrecise ? delta / cellSize : delta * TerminalMouseConstants.linesPerWheelNotch
        if pending != 0, (pending > 0) != (amount > 0) {
            pending = 0
        }
        pending += amount
        let whole = pending.rounded(.towardZero)
        pending -= whole
        return Int(whole)
    }

    /// Drops the fraction (a new gesture begins).
    mutating func reset() {
        pending = 0
    }
}
