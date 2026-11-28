import Foundation

/// Failures of installing the shell integration scripts at launch (FR-TERM-19). Terminals still start, without shell
/// integration for that app run.
public enum ShellIntegrationError: Error, LocaleMessageError, Sendable, Equatable {
    /// A script that ships with Kite could not be read from the app; its file name.
    case scriptUnavailable(String)
    /// The wrapper folder or one of its files could not be created or written.
    case cannotWrite(folder: URL)

    /// Readable message (EN + VI) in the process's language. Shows only the last path component, never full paths.
    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The readable message in `locale`'s language, for a view that passes its `\.locale` (Settings, the Command
    /// History card), so the view's language wins over the process's.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .scriptUnavailable(name):
            String(
                localized: "Kite could not read the shell integration script “\(name)”.",
                table: "TerminalErrors",
                bundle: bundle,
                locale: locale
            )
        case let .cannotWrite(folder):
            String(
                localized: "Kite could not write the shell integration files in “\(folder.lastPathComponent)”.",
                table: "TerminalErrors",
                bundle: bundle,
                locale: locale
            )
        }
    }
}
