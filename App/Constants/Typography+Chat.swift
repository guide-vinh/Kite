import SwiftUI

/// Type of the Chat view (CHATVIEW): the Markdown preview's body for prose, smaller tiers for tool rows and notes.
extension Typography {
    /// The user's prompt and the agent's text.
    static let chatBody = FontToken(size: TypeRamp.body)
    /// A tool row's name.
    static let chatToolName = FontToken(size: TypeRamp.body, weight: .semibold)
    /// A tool row's status text and details' captions, notes and the footer.
    static let chatSecondary = FontToken(size: TypeRamp.small)
    /// The "Thought" row.
    static let chatThinking = FontToken(size: TypeRamp.small, italic: true)
    /// An empty or error state's title.
    static let chatStateTitle = FontToken(size: TypeRamp.compactTitle, weight: .semibold)
}
