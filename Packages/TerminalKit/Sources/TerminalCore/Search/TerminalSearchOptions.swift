import Foundation

/// How `TerminalSearch` matches (brief T12 A4).
public struct TerminalSearchOptions: Sendable, Equatable {
    /// False (the default, ADR 0031 D7) folds case; diacritics always count (`a`, `ă`, `â` differ).
    public var caseSensitive: Bool

    public init(caseSensitive: Bool = false) {
        self.caseSensitive = caseSensitive
    }
}
