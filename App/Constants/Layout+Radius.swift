import CoreGraphics

extension Layout {
    /// The Floating Glass corner radii (`docs/design/floating-glass/spec.md` §5, concentric: outer = inner + inset).
    /// Pieces add the rest of the set as they draw it.
    enum Radius {
        /// The window, the editor and terminal panels, the Settings body and the Welcome recents card.
        static let panel: CGFloat = 10
        /// The count badge (a pill 16 pt high).
        static let badge: CGFloat = 8
        /// Editor tab chips, terminal pills and navigator chips.
        static let chip: CGFloat = 7
        /// A breadcrumb crumb's plate.
        static let crumb: CGFloat = 5
    }
}
