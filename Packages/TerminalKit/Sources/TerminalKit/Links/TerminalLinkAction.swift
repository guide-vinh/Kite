import Foundation
import TerminalCore

/// What a ⌘-click on a terminal link does after `TerminalLinkRouting` decided and resolved symlinks (brief T12 B2).
enum TerminalLinkAction: Sendable, Equatable {
    case openWeb(URL)
    /// A file inside the project (symlinks resolved), at the line from the URI fragment if it names one.
    case openInEditor(URL, TerminalFileLine?)
    /// A file outside the project, or with no project (symlinks resolved).
    case revealInFinder(URL)
    case ignore(HyperlinkIgnoreReason)

    /// The kind of action, safe to log (never the URL or the path).
    var logLabel: String {
        switch self {
        case .openWeb: "openWeb"
        case .openInEditor: "openInEditor"
        case .revealInFinder: "revealInFinder"
        case let .ignore(reason): "ignore(\(reason))"
        }
    }
}
