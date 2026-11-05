import AppKit

/// When the terminal overlay scroller shows (brief TS), as a pure value: the inputs the scroller keeps, and the
/// decision for a given moment.
///
/// - System Settings "Show scroll bars" = Always (`NSScroller.preferredScrollerStyle == .legacy`): visible whenever
///   there is something to scroll (still drawn over the content).
/// - Automatically / When scrolling (`.overlay`): visible while the knob is dragged, while the pointer is near the
///   trailing edge, and for `TerminalScrollerTiming.fadeDelay` after the last scroll (or after the pointer left).
/// - Nothing to scroll: hidden in both styles.
struct TerminalScrollerVisibility: Sendable, Equatable {
    /// The system's preferred scroller style.
    var style: NSScroller.Style = .overlay
    /// There is anything to scroll.
    var canScroll = false
    /// The last change of the displayed scroll position (not output that keeps the view where it is), or the moment
    /// the pointer left the edge or a knob drag ended.
    var lastActivity: ContinuousClock.Instant?
    /// The pointer is within `TerminalScrollerLayout.edgeHoverWidth` of the trailing edge.
    var isPointerNearEdge = false
    /// The knob is being dragged.
    var isTracking = false
    /// How long the scroller stays after `lastActivity`.
    var fadeDelay = TerminalScrollerTiming.fadeDelay

    /// Whether the scroller is visible at `now`.
    func isVisible(at now: ContinuousClock.Instant) -> Bool {
        guard canScroll else {
            return false
        }
        if style == .legacy || isPointerNearEdge || isTracking {
            return true
        }
        guard let lastActivity else {
            return false
        }
        return now < lastActivity + fadeDelay
    }

    /// When a scroller visible only because of recent activity hides, if nothing else changes; nil when it does not
    /// hide on its own (hidden already, or held by the style, the pointer or a drag).
    var hideDeadline: ContinuousClock.Instant? {
        guard canScroll, style == .overlay, !isPointerNearEdge, !isTracking, let lastActivity else {
            return nil
        }
        return lastActivity + fadeDelay
    }

    /// The knob style for a background of brightness `luma` (0 … 1): the light knob on a dark background, the dark
    /// knob on a light one, the system default when the background is unknown.
    static func knobStyle(backgroundLuma luma: Double?) -> NSScroller.KnobStyle {
        guard let luma else {
            return .default
        }
        return luma < TerminalScrollerLayout.darkBackgroundLumaThreshold ? .light : .dark
    }
}
