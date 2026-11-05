import CoreGraphics

extension Layout {
    /// The Floating Glass corner radii (`docs/design/floating-glass/spec.md` §5, concentric: outer = inner + inset).
    /// Pieces add the rest of the set as they draw it.
    enum Radius {
        /// The window, the editor and terminal panels, the Settings body and the Welcome recents card.
        static let panel: CGFloat = 10
        /// The rail footer buttons (32 × 32), the expanded rail rows and footer rows.
        static let railButton: CGFloat = 9
        /// The count badge (a pill 16 pt high).
        static let badge: CGFloat = 8
        /// Editor tab chips, terminal pills and navigator chips.
        static let chip: CGFloat = 7
        /// Sidebar rows (the hover plate and the selection).
        static let row: CGFloat = 6
        /// A breadcrumb crumb's plate.
        static let crumb: CGFloat = 5
        /// Key caps and the conflict status letter's plate.
        static let keyCap: CGFloat = 4
        /// The pane empty state's glyph plate (56 pt, editor).
        static let paneEmptyStatePlate: CGFloat = 14
        /// The compact empty state's glyph plate (48 pt, terminal and sidebar).
        static let compactEmptyStatePlate: CGFloat = 12
    }
}
