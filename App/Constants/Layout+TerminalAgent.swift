import CoreGraphics

/// Sizes of the terminal header's agent picker and the pills' agent-state marks (step 50 A2, A3).
extension Layout {
    /// Width of the chevron that opens the sparkle's agent menu, right after the 24 pt sparkle (same height).
    static let terminalAgentChevronWidth: ScalableLength = 14
    /// Point size of that chevron (semibold, as the overflow button's).
    static let terminalAgentChevronGlyphSize: ScalableLength = 8
    /// Diameter of the "working" ring drawn around a pill's leading mark. Drawn as an overlay, so it never widens the
    /// pill: it reaches 2 pt past the 11 pt sparkle on each side, inside the pill's padding and inner gap.
    static let terminalPillWorkingRingSize: ScalableLength = 15
    /// Diameter of the ring around the 7 pt running dot: 2 pt clear of the dot, so it stays inside the 6 pt gap
    /// before the title.
    static let terminalPillWorkingDotRingSize: ScalableLength = 11
    /// Line width of the "working" ring.
    static let terminalPillWorkingRingLineWidth: ScalableLength = 1.5
    /// The share of the ring an indeterminate "working" mark draws (the rest is the gap that shows it turning).
    static let terminalPillWorkingArc: CGFloat = 0.7
    /// The ring's opacity: quiet next to the sparkle and the title.
    static let terminalPillWorkingRingOpacity: Double = 0.8
    /// Where the "working" ring starts: the top of the circle.
    static let terminalPillWorkingRingStartDegrees: Double = -90
    /// The largest percentage OSC 9;4 reports.
    static let terminalAgentFullProgress: Double = 100
    /// Lines the Resume offer's message may take (G4): two, so Vietnamese at Extra Large in a narrow panel wraps
    /// instead of being cut, and the bar grows past its 32 pt minimum only then.
    static let terminalResumeBarLineLimit = 2
}
