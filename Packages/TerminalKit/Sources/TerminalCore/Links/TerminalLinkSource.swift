import Foundation

/// Where a link under the pointer comes from (brief T12 A3).
public enum TerminalLinkSource: Sendable, Equatable {
    /// An OSC 8 hyperlink the program printed.
    case osc8
    /// A URL found in the text by `TerminalURLDetector`.
    case detected
}
