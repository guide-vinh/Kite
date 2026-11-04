import Foundation

/// What changed on a screen since the last `takeChanges()` (TE-SCR-12).
///
/// A renderer applies `scrolledUp` first (shift the drawn rows up by that many lines), then redraws `dirtyRows`
/// (indices in the current screen), or everything when `needsFullRedraw` is set.
public struct TerminalScreenChanges: Sendable, Equatable {
    /// Rows whose contents or soft-wrap mark changed, including rows newly exposed by a scroll.
    public var dirtyRows: IndexSet
    /// Lines the full-screen scroll region scrolled up. A scroll of a partial region marks its rows dirty instead.
    public var scrolledUp: Int
    /// The whole screen must be redrawn (resize, screen switch, reset; also a new screen).
    public var needsFullRedraw: Bool

    public init(dirtyRows: IndexSet = IndexSet(), scrolledUp: Int = 0, needsFullRedraw: Bool = false) {
        self.dirtyRows = dirtyRows
        self.scrolledUp = scrolledUp
        self.needsFullRedraw = needsFullRedraw
    }
}
