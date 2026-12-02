import SwiftUI

/// Type around the Chat view (CHATVIEW): the pane header's name and A's "Terminal | Chat" segments.
extension Typography {
    /// "Chat" in the pane header.
    static let chatPaneTitle = FontToken(size: TypeRamp.small, weight: .semibold)
    /// A segment's symbol and title on the tab bar.
    static let chatSegment = FontToken(size: TypeRamp.small, weight: .medium)
}
