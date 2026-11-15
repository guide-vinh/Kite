/// When a rail tile's hover hint (`ProjectRailPopoverView`) shows (report R1): only after the pointer has rested on
/// the tile for `Timing.projectRailPopoverDelay` (the tile restarts the wait on every hover change, so moving across
/// tiles opens none); gone at once when the pointer leaves or presses the tile; after a press, not again until the
/// pointer has left the tile. The hint never takes the pointer, so its own hover plays no part.
struct ProjectRailHintState: Equatable {
    private(set) var isHovered = false
    private(set) var isShown = false
    /// A press since the pointer entered: no hint until it leaves.
    private(set) var isSuppressed = false

    /// The tile should start (or restart) the delay: the pointer rests on it and no hint shows or is suppressed.
    var wantsDelay: Bool {
        isHovered && !isShown && !isSuppressed
    }

    mutating func hoverChanged(_ inside: Bool) {
        isHovered = inside
        if !inside {
            isShown = false
            isSuppressed = false
        }
    }

    /// A mouse-down on the tile (a click or the start of a drag).
    mutating func pressed() {
        isShown = false
        isSuppressed = true
    }

    /// The delay ran out without a hover change.
    mutating func delayElapsed() {
        isShown = wantsDelay
    }
}
