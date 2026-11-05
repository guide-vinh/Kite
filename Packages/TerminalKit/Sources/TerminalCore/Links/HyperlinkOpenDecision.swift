import Foundation

/// What to do when the user clicks a link in the terminal (`HyperlinkOpenPolicy`).
public enum HyperlinkOpenDecision: Sendable, Equatable {
    /// Open an `http` / `https` URL in the browser.
    case openWeb(URL)
    /// Open a local file inside the project in Kite's editor (standardized absolute path).
    case openInEditor(path: String)
    /// Show a local file outside the project (or with no project) in Finder; never launch it.
    case revealInFinder(path: String)
    /// Do nothing.
    case ignore(HyperlinkIgnoreReason)
}
