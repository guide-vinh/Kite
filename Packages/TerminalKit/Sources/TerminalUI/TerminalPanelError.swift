import CoreKit
import Foundation

/// Why a terminal tab has no running shell to show.
public enum TerminalPanelError: Error, LocaleMessageError, Equatable {
    /// The session could not be started (includes `.noUsableShell` when no login shell exists).
    case start(TerminalError)
    /// The session's view is not an `NSView`, so it cannot be shown.
    case unsupportedView

    /// The readable reason, from the start error or the package's strings, in the process's language.
    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The readable reason in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        message(bundle: LanguageBundle.bundle(for: locale, in: .module), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .start(terminalError):
            terminalError.message(locale: locale)
        case .unsupportedView:
            String(localized: "terminal.error.unsupportedView", table: "TerminalUI", bundle: bundle, locale: locale)
        }
    }
}
