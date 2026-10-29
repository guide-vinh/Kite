import AppKit
import SwiftUI

/// Every color and material the views use. Semantic roles map to system colors (they follow light/dark mode, the
/// accent color and accessibility settings); the rest are asset colors from `Assets.xcassets` with light and dark
/// values, read through `KiteTheme`. Views reference only `Palette`; re-skinning Kite means editing the asset catalog.
enum Palette {
    // MARK: Text

    /// Primary text: Kite Sky ink (navy in light, pale sky in dark) instead of black.
    static let label = asset(.label)
    /// Paths, detail keys, descriptions, section headers, hints and meaningful glyphs. The lowest-contrast text role:
    /// tertiary / quaternary are never used for anything a user needs to read (WCAG 4.5:1, see the contrast tests).
    static let secondaryLabel = asset(.secondaryLabel)
    /// Text and glyphs on a focused selection (`selectionFill`): white in both appearances.
    static let onSelection = Color(nsColor: .alternateSelectedControlTextColor)
    /// The accent used as text (branch name): darker than the accent in light, lighter in dark.
    static let accentText = asset(.accentText)
    /// Sun amber text: the Modified letter, the ↑↓ chip, the merge/rebase banner and "Folder not found".
    static let sunText = asset(.sunText)

    // MARK: Surfaces

    /// Pane hairlines and header dividers.
    static let separator = asset(.separator)
    /// The main area (Get Info, the Welcome recents column): warm white / night.
    static let contentBackground = asset(.contentBackground)
    /// Cards (the Get Info card) and raised rows.
    static let cardBackground = asset(.cardBackground)
    /// The terminal tab strip.
    static let tabStripBackground = asset(.tabStripBackground)
    /// The terminal surface (Kite Sky / Kite Night background): around the terminal view and the active tab.
    static let terminalBackground = asset(.terminalBackground)
    /// The soft glow behind the Welcome icon: the Kite accent asset at a low per-appearance opacity
    /// (`KiteTheme.heroGlowCentre`), held near full around the icon and fading to clear (sky in light, a blue glow on
    /// navy in dark).
    static let heroGlow = EllipticalGradient(
        stops: [
            .init(color: KiteTheme.heroGlowCentre, location: 0),
            .init(
                color: KiteTheme.heroGlowCentre.opacity(Layout.welcomeGlowShoulderLevel),
                location: Layout.welcomeGlowShoulderLocation
            ),
            .init(color: Color.clear, location: 1),
        ],
        center: .center
    )
    /// The Welcome brand column: the icon's sky gradient at low saturation (navy in dark).
    static let heroGradient = LinearGradient(
        colors: [asset(.heroTop), asset(.heroBottom)],
        startPoint: .top,
        endPoint: .bottom
    )
    /// The tree's indent guide lines (non-text decoration).
    static let treeIndentGuide = asset(.treeIndentGuide)
    /// No fill (an inactive tab, a placeholder that keeps its size).
    static let clear = Color.clear
    /// Toolbar-like bars (exit bar).
    static let barMaterial: Material = .bar
    /// The sidebar's AppKit material (SwiftUI has no sidebar `Material`); `SidebarBackground` tints it.
    static let sidebarMaterial: NSVisualEffectView.Material = .sidebar
    /// The sky tint drawn over the sidebar material (`SidebarBackground`).
    static let sidebarTint = asset(.sidebarTint)
    /// Opacity of `sidebarTint` over the material: tinted like the design, still showing the native vibrancy.
    static let sidebarTintOpacity = 0.6

    // MARK: Selection

    /// A selected row while its list is focused (white text on it).
    static let selectionFill = asset(.selectionFill)
    /// A selected row while its list is not focused (label text on it).
    static let selectionUnfocused = asset(.selectionUnfocused)

    // MARK: Accent and tints

    /// The app accent: the Kite blue (`AccentColor`, the global accent) unless the user picked a system accent.
    /// Folder symbols, the active terminal tab's indicator line, focus rings.
    static let accent = Color.accentColor
    /// Soft accent fill (branch chip, hover).
    static let accentSoft = asset(.accentSoft)
    /// The prominent button's fill (Welcome "Open Folder…"): white label ≥ 4.5:1 in light and dark.
    static let primaryButtonFill = asset(.primaryButtonFill)
    /// The dot before a running terminal tab's title.
    static let runningIndicator = asset(.runningIndicator)
    /// Error icons.
    static let systemRed = Color(nsColor: .systemRed)
    /// Sun amber fill (↑↓ chip; Modified badges use it through `GitChangeStatus`).
    static let sunFill = asset(.sunFill)
    /// Sun amber 1 pt stroke (merge/rebase banner).
    static let sunStroke = asset(.sunStroke)

    // MARK: Banners

    static let errorBannerBackground = asset(.errorBannerBackground)
    static let errorBannerBorder = asset(.errorBannerBorder)
    static let noticeBackground = asset(.noticeBackground)
    static let gitOperationBannerBackground = sunFill
    static let gitOperationBannerBorder = sunStroke
    static let gitOperationText = sunText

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
