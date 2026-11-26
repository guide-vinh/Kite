import Foundation

/// Every count and size bound of the editor-group checks.
public enum EditorLimits {
    /// The most ⌘Z presses a check sends to get back to the fixture text.
    public static let maxUndoPresses = 20
    /// Points left of the gutter's right edge where a posted click hits the fold-marker column.
    public static let foldMarkerInset: Double = 4
    /// Points right of a folded header line's last character where a posted click hits the "⋯" placeholder.
    public static let placeholderClickOffset: Double = 8
    /// Frame comparisons allow this many points of rounding.
    public static let frameTolerance: Double = 1
    /// A text range laid out narrower or lower than this (points) takes no room: it is folded away.
    public static let hiddenExtent: Double = 1
    /// A wrapped line is at least this many times the height of an unwrapped line.
    public static let wrappedHeightFactor: Double = 1.5
    /// A requested window width smaller than any window may be: the copy clamps it to its minimum.
    public static let narrowestWindowWidth: Double = 1
    /// How often V presses Select Next Occurrence after selecting the first `value`.
    public static let nextOccurrencePresses = 2
    /// Show Whitespace on must change at least this many pixels of the window screenshot (a blinking caret changes
    /// fewer).
    public static let whitespaceMinChangedPixels = 150
    /// Two pixels whose channels differ by more than this count as changed in a screenshot comparison.
    public static let changedChannelDelta = 24
    /// Dark appearance: the mean luminance (0–255) of the window screenshot is below light's by at least this.
    public static let darkLuminanceGap: Double = 40
    /// Deepest level searched for elements in the copy's windows (project windows nest deeply).
    public static let windowSearchDepth = 24
}
