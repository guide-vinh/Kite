import Foundation

/// The VoiceOver name of a terminal pill's title (brief 43 A3): the full session title, after the custom name when
/// the tab has one ("server, zsh — Kite"). The pill itself shows the shorter display title.
enum TerminalTabAccessibilityTitle {
    /// `bundle` selects the string table (a language's `.lproj` in tests).
    static func text(
        customName: String?, sessionTitle: String, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        guard let customName else {
            return sessionTitle
        }
        return String(
            localized: "terminal.tab.renamedLabel", defaultValue: "\(customName), \(sessionTitle)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    @MainActor
    static func text(for tab: TerminalTab) -> String {
        text(customName: tab.customName, sessionTitle: tab.title)
    }
}
