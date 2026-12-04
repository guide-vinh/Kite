import Foundation
import LiveCheckCore

/// How `CopyLauncher` launches the copy. `run` and `relaunch` activate it (their checks need it frontmost);
/// `explore` launches it hidden and without activating it.
struct LaunchOptions: Sendable {
    var appearance: Appearance
    /// English unless a check asks for another UI language for one launch (43.9).
    var language: UILanguage = .english
    var extraArguments: [String] = []
    /// Pre-accepts the Terms & Conditions for this launch (TERMS); `false` only for a check of the launch dialog.
    var acceptsTerms = true
    /// Fixture folders or files the copy opens at launch (`open -a <copy> <url>…`); each must be a fixture.
    var urls: [URL] = []
    /// Variables added to the copy's environment for this launch (AR.relaunch: the fixture `ZDOTDIR`); empty: none.
    var environment: [String: String] = [:]
    var activates = true
    var hides = false
}
