import AppKit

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
    static let sidebarDefaultWidth: Double = 240
    /// Narrowest the sidebar can be dragged.
    static let sidebarMinWidth: Double = 160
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
    /// Spacing between terminal tabs and between a tab's title and its close button.
    static let terminalTabSpacing: CGFloat = 6
    /// Horizontal padding inside one terminal tab.
    static let terminalTabHorizontalPadding: CGFloat = 10
    /// Vertical padding inside one terminal tab.
    static let terminalTabVerticalPadding: CGFloat = 4
    /// Widest a terminal tab can be before its title is truncated.
    static let terminalTabMaxWidth: CGFloat = 200
    /// Corner radius of a terminal tab's background.
    static let terminalTabCornerRadius: CGFloat = 5
    /// Opacity of the selected terminal tab's accent tint.
    static let terminalSelectedTabTintOpacity: Double = 0.15
    /// Horizontal padding of the terminal tab bar.
    static let terminalTabBarPadding: CGFloat = 6
    /// Spacing between the parts of the terminal exit bar and the fallback notice.
    static let terminalBarSpacing: CGFloat = 8
    /// Padding inside the terminal exit bar and the fallback notice.
    static let terminalBarPadding: CGFloat = 8
    /// Opacity of a hidden (non-selected) terminal tab's content; it stays alive but invisible.
    static let hiddenOpacity: Double = 0

    // MARK: Welcome screen

    /// Width of the welcome screen's content column.
    static let welcomeContentWidth: CGFloat = 420
    /// Vertical spacing between welcome screen sections.
    static let welcomeSectionSpacing: CGFloat = 20
    /// Outer padding of the welcome screen.
    static let welcomePadding: CGFloat = 32
    /// Size of the app icon on the welcome screen.
    static let welcomeIconSize: CGFloat = 96
    /// Maximum height of the recent projects list before it scrolls.
    static let recentsMaxHeight: CGFloat = 280
    /// Spacing between the lines of one recent project row.
    static let recentRowLineSpacing: CGFloat = 2
    /// Vertical padding inside one recent project row.
    static let recentRowVerticalPadding: CGFloat = 4
    /// Opacity of a recent project whose folder is missing.
    static let unavailableOpacity: Double = 0.5
    /// Opacity of normal, fully visible content.
    static let fullOpacity: Double = 1

    // MARK: Panes

    /// Spacing between the lines of the main area's project summary.
    static let projectSummarySpacing: CGFloat = 6
    /// Padding around pane content.
    static let panePadding: CGFloat = 16

    // MARK: Error banner

    /// Spacing between the icon, message and dismiss button of the error banner.
    static let bannerSpacing: CGFloat = 10
    /// Padding inside the error banner.
    static let bannerPadding: CGFloat = 12
    /// Padding between the error banner and the window edges.
    static let bannerOuterPadding: CGFloat = 12
    /// Corner radius of the error banner.
    static let bannerCornerRadius: CGFloat = 8
    /// Opacity of the red tint behind the error banner.
    static let bannerTintOpacity: Double = 0.15
    /// Maximum width of the error banner.
    static let bannerMaxWidth: CGFloat = 640

    // MARK: Sidebar

    /// Padding around the sidebar's tab picker and the tree's options row.
    static let sidebarControlPadding: CGFloat = 8
    /// Horizontal indent of one tree level.
    static let treeIndentPerLevel: CGFloat = 14
    /// Width reserved for the disclosure chevron of a tree row (leaf rows keep the same space empty).
    static let treeDisclosureWidth: CGFloat = 12
    /// Spacing between the chevron, icon and name of a tree row.
    static let treeRowSpacing: CGFloat = 4
    /// Spacing between the lines of the git panel header.
    static let gitHeaderSpacing: CGFloat = 4
    /// Spacing between items on one line of the git panel header.
    static let gitHeaderItemSpacing: CGFloat = 8
    /// Spacing between the path and the status label of a git change row.
    static let gitRowSpacing: CGFloat = 6
    /// Spacing between the spinner and the text of a loading state.
    static let loadingSpacing: CGFloat = 8

    // MARK: File details

    /// Spacing between the rows of the file details.
    static let fileDetailSpacing: CGFloat = 8
    /// Size of the icon at the top of the file details.
    static let fileDetailIconSize: CGFloat = 40
}
