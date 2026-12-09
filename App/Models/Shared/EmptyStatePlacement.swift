import SwiftUI

/// Where an empty state sits in its area: centred (the editor and terminal panels), or at the top of the sidebar,
/// `Layout.emptyStateSidebarTopPadding` below the navigator (Fable's review of piece C).
enum EmptyStatePlacement: Sendable, Equatable {
    case centred
    case sidebarTop

    /// The stack's alignment inside its frame.
    var alignment: Alignment {
        self == .centred ? .center : .top
    }

    /// Space above the stack (a length that follows the UI text size).
    var topPadding: ScalableLength {
        self == .centred ? 0 : Layout.emptyStateSidebarTopPadding
    }
}
