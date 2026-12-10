import Foundation

/// Where a link under the pointer comes from (brief T12 A3).
public enum TerminalLinkSource: Sendable, Equatable {
    /// An OSC 8 hyperlink the program printed.
    case osc8
    /// A URL found in the text by `TerminalURLDetector`.
    case detected
    /// A `path:line[:col]` found in the text by `TerminalPathLocationDetector` (brief 49 P3); the target's
    /// `pathLocation` holds it.
    case pathLocation
    /// A path to an image file found by `TerminalImagePathDetector` (G11); the target's `imagePath` holds it.
    case imagePath
    /// A path to a folder found by `TerminalImagePathDetector.folderPath(at:in:)` (FOLDERLINK); the target's
    /// `folderPath` holds it.
    case folderPath
}
