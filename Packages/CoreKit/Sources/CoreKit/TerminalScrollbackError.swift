import Foundation

/// Failures of keeping terminal output between app runs (FR-TERM-25). A tab then comes back without its output.
public enum TerminalScrollbackError: Error, LocaleMessageError, Sendable, Equatable {
    /// The folder or a file in it could not be created, written or deleted.
    case cannotWrite(folder: URL)
    /// A saved file could not be read (or is not UTF-8 text).
    case cannotRead(folder: URL)

    /// Readable message (EN + VI). Shows only the folder's name, never a full path or the file's text.
    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .cannotWrite(folder):
            let name = folder.lastPathComponent
            return String(
                localized: "Kite could not save the terminal output in “\(name)”.",
                table: "TerminalErrors",
                bundle: bundle,
                locale: locale
            )
        case let .cannotRead(folder):
            let name = folder.lastPathComponent
            return String(
                localized: "Kite could not read the saved terminal output in “\(name)”.",
                table: "TerminalErrors",
                bundle: bundle,
                locale: locale
            )
        }
    }
}
