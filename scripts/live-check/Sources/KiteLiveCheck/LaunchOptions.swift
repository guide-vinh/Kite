import Foundation
import LiveCheckCore

/// How `CopyLauncher` launches the copy. `run` and `relaunch` activate it (their checks need it frontmost);
/// `explore` launches it hidden and without activating it.
struct LaunchOptions: Sendable {
    var appearance: Appearance
    /// English unless a check asks for another UI language for one launch (43.9).
    var language: UILanguage = .english
    var extraArguments: [String] = []
    /// Fixture folders or files the copy opens at launch (`open -a <copy> <url>…`); each must be a fixture.
    var urls: [URL] = []
    var activates = true
    var hides = false
}
