import CoreGraphics

/// Which edges of the menu bar panel's session list fade (step 51): the bottom while more rows lie below the visible
/// part, the top once the list is scrolled down, so a list cut mid-row shows that it scrolls. A list that fits fades
/// nowhere. Pure.
struct MenuBarScrollCue: Equatable, Sendable {
    let fadesTop: Bool
    let fadesBottom: Bool

    /// Offsets within this many points of an end count as that end (scroll positions are not whole points).
    static let tolerance: CGFloat = 0.5

    /// - Parameters:
    ///   - offset: how far the list is scrolled down (0 at the top).
    ///   - contentHeight: the whole list's height.
    ///   - viewportHeight: the visible part's height.
    init(offset: CGFloat, contentHeight: CGFloat, viewportHeight: CGFloat) {
        fadesTop = offset > Self.tolerance
        fadesBottom = offset + viewportHeight < contentHeight - Self.tolerance
    }
}
