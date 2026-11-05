/// How step 10 built the key events of a run (round B drives the real view with both).
public enum IMEEventBuilder: String, CaseIterable, Sendable {
    /// `NSEvent.keyEvent(with:…)`.
    case appKit
    /// A `CGEvent` keyboard event with a Unicode string, as OpenKey posts it.
    case coreGraphics
}
