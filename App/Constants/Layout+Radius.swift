import CoreGraphics

extension Layout {
    /// The Floating Glass corner radii (`docs/design/floating-glass/spec.md` §5, concentric: outer = inner + inset).
    /// The set is 12 / 10 / 9 / 8 / 7 / 6 / 5 / 4 (3, the search hit, arrives with the popups, piece E); each case
    /// names
    /// the role it is used for.
    enum Radius {
        // MARK: 12

        /// Popover cards (Search Everywhere, Find in Files, quick switcher) and the rail's 40 pt plates (hover,
        /// pressed, active: the 32 pt avatar + 4 pt inset).
        static let popover: CGFloat = 12
        /// The compact empty state's glyph plate (48 pt, terminal and sidebar).
        static let compactEmptyStatePlate: CGFloat = 12

        // MARK: 10

        /// The window, the editor and terminal panels, the Settings body, the Welcome recents card and the Get Info
        /// card.
        static let panel: CGFloat = 10

        // MARK: 9

        /// The rail footer buttons (32 × 32), the expanded rail rows and footer rows.
        static let railButton: CGFloat = 9

        // MARK: 8

        /// Settings group boxes and theme swatches, segmented control tracks, the Welcome primary button and recent
        /// rows, inset banners and the terminal preview.
        static let group: CGFloat = 8
        /// A 32 pt project avatar (the rail).
        static let avatar: CGFloat = 8
        /// The count badge (a pill 16 pt high).
        static let badge: CGFloat = 8

        // MARK: 7

        /// Editor tab chips, terminal pills, navigator chips, Settings tabs and 28 pt buttons.
        static let chip: CGFloat = 7
        /// A 26–28 pt project avatar (Welcome recents).
        static let smallAvatar: CGFloat = 7

        // MARK: 6

        /// Sidebar rows (the hover plate and the selection).
        static let row: CGFloat = 6
        /// 24 × 24 icon buttons (`IconButtonStyle`).
        static let iconButton: CGFloat = 6

        // MARK: 5

        /// A breadcrumb crumb's plate and a Settings segmented control's inner chip.
        static let crumb: CGFloat = 5
        /// A Settings segmented control's selected item (inside the 8 pt track, 3 pt inset).
        static let segment: CGFloat = 5

        // MARK: 4

        /// Key caps and the conflict status letter's plate.
        static let keyCap: CGFloat = 4

        // MARK: Empty states

        /// The pane empty state's glyph plate (56 pt, editor).
        static let paneEmptyStatePlate: CGFloat = 14
    }
}
