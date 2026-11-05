import AppKit
import TerminalCore

/// One wheel or trackpad scroll event, independent of `NSEvent` so tests can give exact deltas (brief T11 B).
struct TerminalWheelInput: Sendable, Equatable {
    /// Positive = left (content moves right).
    var deltaX: CGFloat
    /// Positive = up, toward older lines (content moves down).
    var deltaY: CGFloat
    /// Trackpad (or Magic Mouse) deltas in points; otherwise wheel steps.
    var isPrecise: Bool
    /// A new trackpad gesture starts: fractions left from the previous one are dropped. Momentum events after the
    /// fingers lift keep scrolling like the gesture itself.
    var beginsGesture: Bool
    var modifiers: MouseModifiers

    init(
        deltaX: CGFloat = 0, deltaY: CGFloat, isPrecise: Bool, beginsGesture: Bool = false,
        modifiers: MouseModifiers = []
    ) {
        self.deltaX = deltaX
        self.deltaY = deltaY
        self.isPrecise = isPrecise
        self.beginsGesture = beginsGesture
        self.modifiers = modifiers
    }

    init(event: NSEvent) {
        deltaX = event.scrollingDeltaX
        deltaY = event.scrollingDeltaY
        isPrecise = event.hasPreciseScrollingDeltas
        beginsGesture = event.phase.contains(.began) || event.phase.contains(.mayBegin)
        modifiers = TerminalMouseRouter.modifiers(from: event.modifierFlags)
    }
}
