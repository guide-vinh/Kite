import Foundation

/// Why a Settings value cannot be used as the command of a new AI session.
public enum AISessionCommandError: Error, LocaleMessageError, Sendable, Equatable {
    /// The value holds a control character (Unicode category Cc: line breaks, tab, escape …). It could end the line
    /// early when typed at the shell's prompt, so it is refused rather than cleaned up.
    case containsControlCharacter

    /// Readable message (EN + VI) in the process's language.
    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The readable message in `locale`'s language, for a view that passes its `\.locale` (Settings, the terminal
    /// panel's notice), so the view's language wins over the process's.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .containsControlCharacter:
            String(
                localized: "The AI session command cannot contain line breaks, tabs or other control characters.",
                table: "TerminalErrors",
                bundle: bundle,
                locale: locale
            )
        }
    }
}
