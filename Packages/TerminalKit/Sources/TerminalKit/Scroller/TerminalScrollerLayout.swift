import CoreGraphics

/// Sizes and fractions of the terminal overlay scroller (brief TS; CLAUDE.md §4: no inline numbers).
enum TerminalScrollerLayout {
    /// Smallest knob, as a fraction of the track, so a huge scrollback still leaves a knob to grab (the floor
    /// SwiftTerm's own `scrollThumbsize` uses).
    static let minimumKnobProportion: CGFloat = 0.01
    /// How close to the trailing edge, in points, the pointer reveals the scroller.
    static let edgeHoverWidth: CGFloat = 16
    /// Backgrounds darker than this luma (0 … 1) get the light knob, lighter ones the dark knob.
    static let darkBackgroundLumaThreshold = 0.5
}
