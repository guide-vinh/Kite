import Foundation

/// Failures of the command history (FR-TERM-20). Messages name no path and no command.
public enum CommandHistoryError: Error, LocaleMessageError, Sendable, Equatable {
    /// The project's saved history exists but cannot be read (damaged, or from a newer Kite). It is kept as it is
    /// until the user clears it.
    case unreadable
    /// The history could not be saved.
    case cannotWrite
    /// The saved history could not be deleted.
    case cannotDelete

    /// Readable message (EN + VI) in the process's language.
    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The readable message in `locale`'s language, for a view that passes its `\.locale` (the Command History
    /// card), so the view's language wins over the process's.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .unreadable:
            String(
                localized: "Kite could not read this project’s command history. Clear it to start a new one.",
                table: "TerminalErrors",
                bundle: bundle,
                locale: locale
            )
        case .cannotWrite:
            String(
                localized: "Kite could not save the command history.",
                table: "TerminalErrors", bundle: bundle, locale: locale
            )
        case .cannotDelete:
            String(
                localized: "Kite could not delete the command history.",
                table: "TerminalErrors", bundle: bundle, locale: locale
            )
        }
    }
}
