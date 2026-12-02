import Foundation

/// Where a tab's Chat shows (CHATVIEW, PO 2026-12-02): beside the terminal (B, the default, with a maximize button in
/// its header) or in place of the terminal (A, a "Terminal | Chat" switch on the tab bar). ⌃⌘C toggles it in both.
enum ChatLayout: String, Codable, Sendable, CaseIterable {
    /// A pane on the trailing side of the tab's terminal.
    case besideTerminal
    /// The whole terminal area, switched with the tab bar's "Terminal | Chat" control.
    case inPlaceOfTerminal

    /// The Settings choice's title.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .besideTerminal:
            String(localized: "chat.layout.besideTerminal", table: "Chat", bundle: bundle, locale: locale)
        case .inPlaceOfTerminal:
            String(localized: "chat.layout.inPlaceOfTerminal", table: "Chat", bundle: bundle, locale: locale)
        }
    }
}
