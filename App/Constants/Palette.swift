import AppKit
import SwiftUI

/// Every color and material the views use. Semantic roles map to system colors (they follow light/dark mode, the
/// accent color and accessibility settings); the rest are asset colors from `Assets.xcassets` with light and dark
/// values, read through `KiteTheme`. Views reference only `Palette`; re-skinning Kite means editing the asset catalog.
enum Palette {
    // MARK: Text

    /// Primary text.
    static let label = Color(nsColor: .labelColor)
    /// Paths, detail keys, descriptions, section headers, hints and meaningful glyphs. The lowest-contrast text role:
    /// tertiary / quaternary are never used for anything a user needs to read (WCAG 4.5:1, see the contrast tests).
    /// An asset, not `secondaryLabelColor`: the system color is black at 50 % in light mode (3.95:1 on white), below
    /// WCAG 4.5:1. Light: black at 60 %; dark: white at 55 % (as the system).
    static let secondaryLabel = asset(.secondaryLabel)
    /// Text and glyphs on a selected (accent-filled) row.
    static let onSelection = Color(nsColor: .alternateSelectedControlTextColor)

    // MARK: Surfaces

    /// Pane hairlines and header dividers.
    static let separator = Color(nsColor: .separatorColor)
    /// Main area and terminal surface.
    static let textBackground = Color(nsColor: .textBackgroundColor)
    /// The terminal surface (Kite Light / Kite Dark background): around the terminal view and the active tab.
    static let terminalBackground = asset(.terminalBackground)
    /// The Welcome brand column.
    static let controlBackground = Color(nsColor: .controlBackgroundColor)
    /// The tree's indent guide lines (non-text decoration).
    static let treeIndentGuide = asset(.treeIndentGuide)
    /// Fill of the Changes section count capsules.
    static let countCapsule = Color(nsColor: .quaternarySystemFill)
    /// No fill (an inactive tab, a placeholder that keeps its size).
    static let clear = Color.clear
    /// Toolbar-like bars (terminal tab bar, exit bar).
    static let barMaterial: Material = .bar
    /// The sidebar and the Welcome recents column (AppKit material; SwiftUI has no sidebar `Material`).
    static let sidebarMaterial: NSVisualEffectView.Material = .sidebar

    // MARK: Accent and tints

    /// The app accent: the Kite blue (`AccentColor`, the global accent) unless the user picked a system accent.
    /// Folder symbols, selection, the active terminal tab's indicator line, prominent buttons.
    static let accent = Color.accentColor
    /// The prominent button's fill (Welcome "Open Folder…"): white label ≥ 4.5:1 in light and dark.
    static let primaryButtonFill = asset(.primaryButtonFill)
    /// The dot before a running terminal tab's title.
    static let runningIndicator = asset(.runningIndicator)
    /// Error icons and the "Folder not found" marker.
    static let systemRed = Color(nsColor: .systemRed)

    // MARK: Banners

    static let errorBannerBackground = asset(.errorBannerBackground)
    static let errorBannerBorder = asset(.errorBannerBorder)
    static let noticeBackground = asset(.noticeBackground)
    static let gitOperationBannerBackground = asset(.gitOperationBannerBackground)
    static let gitOperationBannerBorder = asset(.gitOperationBannerBorder)
    static let gitOperationText = asset(.gitOperationText)

    // MARK: Status badges

    /// Badge fill on a selected row (the letter then uses `onSelection`).
    static let statusBadgeOnSelection = asset(.statusBadgeOnSelection)

    /// Badge fill for `status`.
    static func statusBadgeBackground(_ status: GitChangeStatus) -> Color {
        asset(status.badgeBackgroundAsset)
    }

    /// Badge letter color for `status`.
    static func statusBadgeText(_ status: GitChangeStatus) -> Color {
        asset(status.badgeTextAsset)
    }

    /// The asset color `name` from the app bundle.
    static func asset(_ name: ColorAssetName) -> Color {
        KiteTheme.color(name)
    }
}
