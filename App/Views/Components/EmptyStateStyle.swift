import SwiftUI

/// Size of an empty state: compact for the sidebar, pane-level for the main area and the terminal panel.
enum EmptyStateStyle: Sendable, Equatable {
    /// Sidebar states (title3 semibold title).
    case compact
    /// Pane states (title2 bold title).
    case pane

    var titleFont: Font {
        switch self {
        case .compact: Typography.compactEmptyStateTitle
        case .pane: Typography.paneEmptyStateTitle
        }
    }
}
