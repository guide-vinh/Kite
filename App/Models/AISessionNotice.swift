import CoreKit
import Foundation

/// New AI Session's notice in the terminal panel.
enum AISessionNotice: Equatable, Sendable {
    /// The login shell cannot run the command's first word; the tab was opened without typing it.
    case toolNotFound(name: String)
    /// The Settings value cannot be used; no tab was opened. The validation error, read in the view's language.
    case invalidCommand(AISessionCommandError)
    /// Resume (G4) found another program in the tab's foreground; nothing was typed.
    case shellBusy

    /// The notice as one string, for the VoiceOver announcement (the panel's view shows the same keys).
    /// `bundle` selects the string table.
    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .toolNotFound(name):
            String(localized: "terminal.aiSession.notFound \(name)", table: "Terminal", bundle: bundle, locale: locale)
        case let .invalidCommand(error):
            error.message(locale: locale)
        case .shellBusy:
            String(localized: "terminal.resume.shellBusy", table: "Terminal", bundle: bundle, locale: locale)
        }
    }
}
