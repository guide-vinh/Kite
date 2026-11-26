import Foundation

/// Every count and size bound of the harness.
public enum Limits {
    /// The third focus loss in one run aborts the run (charter: never steal focus repeatedly).
    public static let maxFocusLosses = 3
    /// Re-activations of the copy before a check, per run (the launch is the first activation; with the
    /// `maxFocusLosses` abort that is never more than three focus takes).
    public static let maxReactivations = 2
    /// Deepest submenu level of the `explore` menu-bar dump.
    public static let menuDumpMaxDepth = 6
    /// Bounded Accessibility search: deepest level and most elements visited.
    public static let axSearchMaxDepth = 14
    public static let axSearchMaxNodes = 6000
    /// Ancestors of a Settings option walked up to find the picker holding all its options (`SettingsSegments`).
    public static let segmentGroupSearchDepth = 4
    /// Default depth of an Accessibility subtree dump.
    public static let axDumpMaxDepth = 8
    /// Longest attribute text shown per element in a dump.
    public static let axDumpMaxValueLength = 80
    /// Two pixels whose channels differ by at most this are "the same colour" for `PixelUniformity`.
    public static let uniformChannelTolerance: UInt8 = 6
    /// An image is uniform when at most this fraction of its pixels differs from the first one.
    public static let uniformMaxDifferingFraction = 0.002
    /// Bytes per RGBA pixel.
    public static let rgbaBytesPerPixel = 4
}
