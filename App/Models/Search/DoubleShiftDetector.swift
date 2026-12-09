import AppKit

/// Decides when two Shift taps make a double-⇧ (Search Everywhere, IntelliJ's key). Pure: it is fed the modifier keys
/// held after each change and every key press, reads the time from an injected clock, and answers `true` for the
/// change that completes the second tap.
///
/// A tap is Shift going down and up with no other key or modifier in between, held shorter than `interval`; the second
/// tap must start within `interval` after the first one ended. A key press, any other modifier (alone or with Shift)
/// or a Shift held too long cancels; a modifier held while cancelling must be released before a new tap starts. After
/// firing it starts over, so three quick taps fire once.
struct DoubleShiftDetector {
    enum Input: Equatable, Sendable {
        /// The modifier keys now held (an `NSEvent.flagsChanged`'s flags).
        case modifiersChanged(NSEvent.ModifierFlags)
        /// Any key went down (an `NSEvent.keyDown`).
        case keyDown
    }

    /// The modifiers that count; Caps Lock and the numeric-pad flag do not.
    private static let countedModifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command, .function]

    private let interval: TimeInterval
    private let now: () -> TimeInterval
    /// When Shift went down for the tap in progress.
    private var shiftDownAt: TimeInterval?
    /// When the first tap of a possible pair ended.
    private var firstTapEndedAt: TimeInterval?
    /// A cancel happened while modifiers were held: nothing counts until all are released.
    private var awaitsRelease = false
    /// The counted modifiers held after the last change.
    private var held: NSEvent.ModifierFlags = []

    /// - Parameters:
    ///   - interval: `Timing.doubleShiftInterval` in the app.
    ///   - now: the current time in seconds (the app passes the system uptime, the base of `NSEvent.timestamp`).
    init(interval: Duration, now: @escaping () -> TimeInterval) {
        let (seconds, attoseconds) = interval.components
        self.interval = TimeInterval(seconds) + TimeInterval(attoseconds) / 1e18
        self.now = now
    }

    /// Feeds one event; `true` when it completes a double-⇧.
    mutating func handle(_ input: Input) -> Bool {
        switch input {
        case .keyDown:
            cancel()
            return false
        case let .modifiersChanged(flags):
            held = flags.intersection(Self.countedModifiers)
            return modifiersChanged()
        }
    }

    private mutating func modifiersChanged() -> Bool {
        if held.isEmpty {
            awaitsRelease = false
            return shiftReleased()
        }
        guard held == .shift, !awaitsRelease else {
            cancel()
            return false
        }
        if shiftDownAt == nil {
            shiftPressed()
        }
        return false
    }

    private mutating func shiftPressed() {
        let time = now()
        if let ended = firstTapEndedAt, time - ended > interval {
            firstTapEndedAt = nil // Too slow: this press starts a new pair.
        }
        shiftDownAt = time
    }

    private mutating func shiftReleased() -> Bool {
        guard let down = shiftDownAt else {
            return false
        }
        shiftDownAt = nil
        let time = now()
        guard time - down < interval else {
            firstTapEndedAt = nil // Held: not a tap.
            return false
        }
        guard firstTapEndedAt != nil else {
            firstTapEndedAt = time
            return false
        }
        firstTapEndedAt = nil
        return true
    }

    private mutating func cancel() {
        shiftDownAt = nil
        firstTapEndedAt = nil
        awaitsRelease = !held.isEmpty
    }
}
