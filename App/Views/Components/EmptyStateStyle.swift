import SwiftUI

/// Size of an empty state (Floating Glass spec §2): pane-level for the editor, compact for the terminal panel and the
/// sidebar.
enum EmptyStateStyle: Sendable, Equatable {
    /// Terminal and sidebar states: 48 pt plate (r12), 22 pt glyph, 14 pt semibold title.
    case compact
    /// The editor state: 56 pt plate (r14), 24 pt glyph, 15 pt semibold title.
    case pane

    var titleFont: Font {
        switch self {
        case .compact: Typography.compactEmptyTitle
        case .pane: Typography.paneEmptyTitle
        }
    }

    var plateSize: CGFloat {
        switch self {
        case .compact: Layout.compactEmptyStatePlateSize
        case .pane: Layout.paneEmptyStatePlateSize
        }
    }

    var plateRadius: CGFloat {
        switch self {
        case .compact: Layout.Radius.compactEmptyStatePlate
        case .pane: Layout.Radius.paneEmptyStatePlate
        }
    }

    /// Side padding around the whole stack.
    var sidePadding: CGFloat {
        switch self {
        case .compact: Layout.compactEmptyStateSidePadding
        case .pane: Layout.emptyStateSidePadding
        }
    }

    var glyphSize: CGFloat {
        switch self {
        case .compact: Layout.compactEmptyStateGlyphSize
        case .pane: Layout.paneEmptyStateGlyphSize
        }
    }
}
