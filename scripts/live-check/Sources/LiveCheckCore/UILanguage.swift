import Foundation

/// The UI language of one launch of the copy, asked for by launch arguments (the system setting is never changed).
/// Every launch is English unless a check asks for Vietnamese for itself (43.9); the next launch is English again.
public enum UILanguage: String, Sendable, CaseIterable {
    case english = "en"
    case vietnamese = "vi"

    public var launchArguments: [String] {
        switch self {
        case .english: ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        case .vietnamese: ["-AppleLanguages", "(vi)", "-AppleLocale", "vi_VN"]
        }
    }
}
