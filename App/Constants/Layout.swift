import AppKit
import SwiftUI

/// Every size, spacing, padding and opacity used by the app's views.
enum Layout {
    // MARK: Window

    /// Smallest window width; leaves room for the sidebar minimum plus the main area minimum.
    static let windowMinWidth: CGFloat = 640
    /// Smallest window height; leaves room for the main area minimum plus the bottom panel minimum.
    static let windowMinHeight: CGFloat = 420
    /// Window width on first launch.
    static let windowDefaultWidth: CGFloat = 1100
    /// Window height on first launch.
    static let windowDefaultHeight: CGFloat = 720

    // MARK: Workspace split

    /// Sidebar width used when nothing is stored.
    static let sidebarDefaultWidth: Double = 260
    /// Narrowest the sidebar can be dragged.
    static let sidebarMinWidth: Double = 190
    /// Widest the sidebar can be dragged.
    static let sidebarMaxWidth: Double = 480
    /// Bottom panel height used when nothing is stored.
    static let bottomPanelDefaultHeight: Double = 220
    /// Shortest the bottom panel can be dragged.
    static let bottomPanelMinHeight: Double = 100
    /// Tallest the bottom panel can be dragged.
    static let bottomPanelMaxHeight: Double = 600
    /// Narrowest the main area may become when the sidebar is dragged.
    static let mainAreaMinWidth: Double = 300
    /// Shortest the main area may become when the bottom panel is dragged.
    static let mainAreaMinHeight: Double = 120
    /// Smallest pane size change (in points) treated as a divider move; smaller differences are pixel rounding.
    static let paneSizeChangeThreshold: Double = 1
    /// Holding priority of the sidebar and bottom panel: higher than the main area so window resizes go there.
    static let sidePaneHoldingPriority = NSLayoutConstraint.Priority(rawValue: 260)
    /// Holding priority of the main area: the lowest, so it absorbs window resizes.
    static let mainPaneHoldingPriority = NSLayoutConstraint.Priority(rawValue: 250)

    // MARK: Terminal

    /// Terminal font size used when nothing is stored.
    static let terminalDefaultFontSize: Double = 13
    /// Height of the terminal tab bar.
    static let terminalTabBarHeight: CGFloat = 30
    /// Narrowest a terminal tab may become; with more tabs than fit, the tab strip scrolls.
    static let terminalTabMinWidth: CGFloat = 120
    /// Widest a terminal tab may become (tabs are natural-width and left-aligned up to this).
    static let terminalTabMaxWidth: CGFloat = 220
    /// Diameter of the green dot before a running tab's title.
    static let terminalRunningDotSize: CGFloat = 6
    /// Horizontal inset of a terminal tab's centered title on both sides (keeps it clear of the close button).
    static let terminalTabTitleInset: CGFloat = 28
    /// Point size of a terminal tab's close glyph.
    static let terminalTabCloseGlyphSize: CGFloat = 9
    /// Opacity of a hidden (non-selected) terminal tab's content; it stays alive but invisible.
    static let hiddenOpacity: Double = 0

    // MARK: Welcome screen

    /// Size of the app icon on the welcome screen.
    static let welcomeIconSize: CGFloat = 128
    /// Opacity of normal, fully visible content.
    static let fullOpacity: Double = 1

    // MARK: Sidebar

    /// Horizontal indent of one tree level (the chevron plus the gap to the icon).
    static let treeIndentPerLevel: CGFloat = 16
    /// Insets of a sidebar list row (tree and changes): no vertical inset, so a row is exactly its 24 / 26 pt
    /// height (the sidebar list's default vertical insets made rows ≈32 pt).
    static let sidebarRowInsets = EdgeInsets()
    /// Width reserved for the disclosure chevron of a tree row (leaf rows keep the same space empty).
    static let treeDisclosureWidth: CGFloat = 12
    /// Width of one tree indent guide line.
    static let treeIndentGuideWidth: CGFloat = 1

    // MARK: File details

    /// Size of the real icon of the main area's Get Info block (design: 64–96).
    static let fileDetailIconSize: CGFloat = 64
    /// Point size of an SF Symbol shown in place of a real icon, relative to the icon's box (16 pt row → 13 pt,
    /// the body size the round-1 row symbols had).
    static let symbolToIconScale: CGFloat = 0.8
}
