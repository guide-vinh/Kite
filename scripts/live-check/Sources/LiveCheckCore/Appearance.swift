import Foundation

/// Appearance of one launch of the copy. Dark is requested with the `-AppleInterfaceStyle Dark` launch argument, so
/// the system setting is never changed; light passes nothing.
public enum Appearance: String, Sendable, CaseIterable {
    case light
    case dark

    public var launchArguments: [String] {
        switch self {
        case .light: []
        case .dark: ["-AppleInterfaceStyle", "Dark"]
        }
    }
}
