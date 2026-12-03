import Foundation

/// The English texts and identifiers the LIVEFREE checks (`LF.*`) look for in the copy (App sources: `TermsDialog`,
/// `ChatToggleControl`, `ChatPaneHeader`; Terms.xcstrings, Chat.xcstrings).
public enum LiveFreeLabels {
    /// The Terms sheet's default button (`TermsDialog.AccessibilityID.defaultButton`): Accept at launch.
    public static let termsDefaultButton = "terms.default"
    /// The Terms sheet's Quit Kite button (`TermsDialog.AccessibilityID.quit`), only at launch.
    public static let termsQuitButton = "terms.quit"
    /// The Chat control beside the terminal (layout B) and the Chat segment (layout A).
    public static let chatToggle = "Chat"
    /// The open Chat pane's Close button (`chat.pane.close`): present exactly while a Chat pane is open.
    public static let chatClose = "Close Chat"
    /// The project used by LF.chat (a fixture under `projects/`).
    public static let chatProject = "p1"
    /// The projects LF.rail opens, in order.
    public static let railProjects = ["p1", "p2", "p3"]
}
