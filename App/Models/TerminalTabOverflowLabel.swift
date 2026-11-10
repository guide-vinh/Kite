import Foundation

/// The terminal strip overflow button's tooltip and VoiceOver label (brief 42 Peer 6 fix round 1): "2 more tabs",
/// plural-correct through the String Catalog (`terminal.overflow.label`).
enum TerminalTabOverflowLabel {
    /// "<n> more tab(s)". `bundle` selects the string table (a language's `.lproj` in tests).
    static func text(hiddenCount: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "terminal.overflow.label", defaultValue: "\(hiddenCount) more tabs",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }
}
