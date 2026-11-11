import Foundation

/// The launch arguments of every launch of the copy (`run`, `relaunch`, `explore`, the fresh relaunch after a broken
/// check): English UI first (`-AppleLanguages (en) -AppleLocale en_US`, so the English labels the checks look for hold
/// whatever the system language is; the system setting is never changed), then the appearance's arguments, then a
/// check's extra arguments.
public enum LaunchArguments {
    public static let englishUI = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]

    public static func build(appearance: Appearance, extra: [String] = []) -> [String] {
        englishUI + appearance.launchArguments + extra
    }
}
