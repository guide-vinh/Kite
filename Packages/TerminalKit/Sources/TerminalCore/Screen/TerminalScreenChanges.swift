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
    /// Lines added to the scrollback since `scrollbackCleared` was last set (or since the last take). Lines the
    /// caps dropped again are included; read `TerminalScreen.scrollbackCount` for the current count.
    public var scrollbackLinesAdded: Int
    /// The scrollback was cleared (ED 3, RIS). A renderer drops its scrollback first, then adds
    /// `scrollbackLinesAdded` lines.
    public var scrollbackCleared: Bool

    public init(
        dirtyRows: IndexSet = IndexSet(),
        scrolledUp: Int = 0,
        needsFullRedraw: Bool = false,
        scrollbackLinesAdded: Int = 0,
        scrollbackCleared: Bool = false
    ) {
        self.dirtyRows = dirtyRows
        self.scrolledUp = scrolledUp
        self.needsFullRedraw = needsFullRedraw
        self.scrollbackLinesAdded = scrollbackLinesAdded
        self.scrollbackCleared = scrollbackCleared
    }
}
