import AppKit

/// The terminal's overlay scroller (brief TS), used by both engines: an `NSScroller` subview over the trailing edge of
/// its host (the overlay scroller width), taking no column of width. It shows and fades as `TerminalScrollerVisibility`
/// decides (style from System Settings, followed live; recent scrolling; the pointer near the edge; a knob drag),
/// picks its knob style from the host's background brightness and reports knob drags through `onKnobMove`.
///
/// It draws only the knob, in the `.legacy` scroller style with the track suppressed: an `.overlay`-styled
/// `NSScroller` outside an `NSScrollView` keeps its track layer opaque and its knob layer transparent (only the scroll
/// view animates them, through private API), which is the permanent bar SwiftTerm showed. The fading is done here
/// with `alphaValue`. Hidden means `isHidden` (after the fade), so it neither draws nor takes clicks at rest.
@MainActor
final class TerminalOverlayScroller: NSScroller {
    /// Called while the knob is dragged (or the track clicked) with the new position, 0 (top) … 1 (live bottom).
    var onKnobMove: ((_ position: Double) -> Void)?
    /// The host's background brightness (0 … 1) or nil when unknown; read whenever the scroller refreshes.
    var backgroundLuma: @MainActor () -> Double? = { nil }
    /// The clock. A test seam.
    var now: @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    /// The system's preferred scroller style, re-read on `preferredScrollerStyleDidChangeNotification`. A test seam.
    var preferredStyle: @MainActor () -> NSScroller.Style = { NSScroller.preferredScrollerStyle }
    /// What the knob shows, as last given to `update(_:)`.
    private(set) var metrics = TerminalScrollerMetrics.unscrollable
    /// The visibility inputs, as last updated.
    private(set) var visibility = TerminalScrollerVisibility()
    /// Whether the scroller is (fading toward) visible.
    private(set) var isRevealed = false
    private let edgeTracker = TerminalScrollerEdgeTracker()
    private var fadeTask: Task<Void, Never>?
    /// The hide deadline `fadeTask` waits for, so a refresh per frame does not restart it.
    private var scheduledDeadline: ContinuousClock.Instant?

    /// A hidden scroller that observes the preferred style on `notificationCenter`; `attach(to:)` puts it on a host.
    init(notificationCenter: NotificationCenter = .default) {
        super.init(frame: .zero)
        scrollerStyle = .legacy // Drawn by `drawKnob()`, so the knob shows; see the type comment.
        controlSize = .regular
        autoresizingMask = [.minXMargin, .height]
        isEnabled = false
        alphaValue = 0
        isHidden = true
        target = self
        action = #selector(knobDidMove(_:))
        edgeTracker.onChange = { [weak self] near in
            self?.pointerNearEdgeDidChange(near)
        }
        notificationCenter.addObserver(
            self, selector: #selector(preferredStyleDidChange(_:)),
            name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil
        )
    }

    /// Adds the scroller on top of `host`'s subviews, over its trailing edge, and starts tracking the pointer there.
    func attach(to host: NSView) {
        host.addSubview(self, positioned: .above, relativeTo: nil)
        edgeTracker.attach(to: host)
        layoutInHost()
        refresh()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// New content or position, without counting as a scroll (output, resize, screen switch): the knob follows, and
    /// the scroller hides when there is nothing left to scroll.
    func update(_ metrics: TerminalScrollerMetrics) {
        if metrics != self.metrics {
            self.metrics = metrics
            isEnabled = metrics.canScroll
            doubleValue = metrics.position
            knobProportion = metrics.knobProportion
        }
        visibility.canScroll = metrics.canScroll
        layoutInHost()
        refresh()
    }

    /// The displayed scroll position changed (wheel, keys, find, input that returns to the bottom): show the
    /// scroller and fade it after the delay.
    func noteScrollActivity() {
        visibility.lastActivity = now()
        refresh()
    }

    /// Re-reads the style and the background and shows or hides the scroller for the current moment.
    func refresh() {
        visibility.style = preferredStyle()
        if scrollerStyle != .legacy {
            scrollerStyle = .legacy // Kept even if AppKit re-styles scrollers on a preference change.
        }
        let style = TerminalScrollerVisibility.knobStyle(backgroundLuma: backgroundLuma())
        if knobStyle != style {
            knobStyle = style
        }
        let visible = visibility.isVisible(at: now())
        if visible != isRevealed {
            isRevealed = visible
            fade(toVisible: visible)
        }
        scheduleFade()
    }

    /// Covers the trailing `scrollerWidth` points of the host, full height.
    func layoutInHost() {
        guard let host = superview else {
            return
        }
        let width = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay)
        let bounds = host.bounds
        let rect = NSRect(x: bounds.maxX - width, y: bounds.minY, width: width, height: bounds.height)
        if frame != rect {
            frame = rect
        }
    }

    /// No track: only the knob is drawn over the content.
    override func drawKnobSlot(in _: NSRect, highlight _: Bool) {}

    override func hitTest(_ point: NSPoint) -> NSView? {
        isRevealed ? super.hitTest(point) : nil
    }

    override func mouseDown(with event: NSEvent) {
        visibility.isTracking = true
        refresh()
        super.mouseDown(with: event) // NSScroller tracks the knob until the mouse goes up.
        visibility.isTracking = false
        noteScrollActivity()
    }

    @objc private func knobDidMove(_: NSScroller) {
        switch hitPart {
        case .knob, .knobSlot:
            onKnobMove?(doubleValue)
        default:
            break
        }
    }

    @objc private func preferredStyleDidChange(_: Notification) {
        refresh()
    }

    private func pointerNearEdgeDidChange(_ near: Bool) {
        visibility.isPointerNearEdge = near
        if !near {
            visibility.lastActivity = now()
        }
        refresh()
    }

    private func fade(toVisible visible: Bool) {
        if visible {
            isHidden = false
        }
        let duration = visible ? TerminalScrollerTiming.fadeInDuration : TerminalScrollerTiming.fadeOutDuration
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.seconds(duration)
            animator().alphaValue = visible ? 1 : 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                self?.finishFade()
            }
        }
    }

    private func finishFade() {
        if !isRevealed {
            isHidden = true
        }
    }

    /// Wakes at the hide deadline (if any) to fade the scroller out; keeps a wake that already waits for it.
    private func scheduleFade() {
        let deadline = isRevealed ? visibility.hideDeadline : nil
        guard deadline != scheduledDeadline else {
            return
        }
        fadeTask?.cancel()
        fadeTask = nil
        scheduledDeadline = deadline
        guard let deadline else {
            return
        }
        let delay = deadline - now()
        fadeTask = Task { [weak self] in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // Cancelled: a newer deadline has its own wake.
            }
            self?.scheduledDeadline = nil
            self?.refresh()
        }
    }

    private static func seconds(_ duration: Duration) -> TimeInterval {
        let (seconds, attoseconds) = duration.components
        return TimeInterval(seconds) + TimeInterval(attoseconds) / attosecondsPerSecond
    }

    private static let attosecondsPerSecond: Double = 1e18
}
