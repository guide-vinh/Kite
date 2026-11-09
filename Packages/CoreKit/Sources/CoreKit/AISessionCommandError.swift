import Foundation

/// Why a Settings value cannot be used as the command of a new AI session.
public enum AISessionCommandError: Error, LocalizedError, Sendable, Equatable {
    /// The value holds a control character (Unicode category Cc: line breaks, tab, escape …). It could end the line
    /// early when typed at the shell's prompt, so it is refused rather than cleaned up.
    case containsControlCharacter

    /// Readable message (EN + VI).
    public var errorDescription: String? {
        switch self {
        case .containsControlCharacter:
            String(
                localized: "The AI session command cannot contain line breaks, tabs or other control characters.",
                table: "TerminalErrors",
                bundle: .module
            )
        }
    }
}
