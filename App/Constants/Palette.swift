import AppKit
import SwiftUI

/// Every color and material the views use, for one theme. Semantic roles map to system colors (they follow light/dark
/// mode and accessibility settings); the rest are the theme's asset colors from `Assets.xcassets` with light and dark
/// values, read through `KiteTheme`. Views read the palette of their window's theme from the environment
/// (`@Environment(\.palette)`); the window root sets it from the app theme setting, so a theme change re-renders every
/// dependent view in every window. Only theme-independent constants (materials, an opacity) are `static`.
struct Palette: Equatable {
    /// The theme whose asset colors this palette reads.
    let theme: ThemeID

    // MARK: Text

    /// Primary text: the theme's ink (e.g. Kite Sky navy in light, pale sky in dark) instead of black.
    var label: Color {
        asset(.label)
    }

    /// Paths, detail keys, descriptions, section headers, hints and meaningful glyphs. The lowest-contrast text role:
    /// tertiary / quaternary are never used for anything a user needs to read (WCAG 4.5:1, see the contrast tests).
    var secondaryLabel: Color {
        asset(.secondaryLabel)
    }

    /// Text and glyphs on a focused selection (`selectionFill`): white in both appearances.
    var onSelection: Color {
        Color(nsColor: .alternateSelectedControlTextColor)
    }

    /// The accent used as text (branch name): darker than the accent in light, lighter in dark.
    var accentText: Color {
        asset(.accentText)
    }

    /// Sun amber text: the Modified letter, the ↑↓ chip, the merge/rebase banner and "Folder not found".
    var sunText: Color {
        asset(.sunText)
    }

    // MARK: Surfaces

    /// Pane hairlines and header dividers.
    var separator: Color {
        asset(.separator)
    }

    /// The main area (Get Info, the Welcome recents column).
    var contentBackground: Color {
        asset(.contentBackground)
    }

    /// Cards (the Get Info card) and raised rows.
    var cardBackground: Color {
        asset(.cardBackground)
    }

    /// The terminal tab strip.
    var tabStripBackground: Color {
        asset(.tabStripBackground)
    }

    /// The terminal surface: the panel around the terminal view. The panel takes it from the *terminal* theme's
    /// palette, so it never shows a seam against the terminal's own background.
    var terminalBackground: Color {
        asset(.terminalBackground)
    }

    /// The soft glow behind the Welcome icon: the theme's accent at a low per-appearance opacity
    /// (`KiteTheme.heroGlowCentre(theme:)`), held near full around the icon and fading to clear.
    var heroGlow: EllipticalGradient {
        let centre = KiteTheme.heroGlowCentre(theme: theme)
        return EllipticalGradient(
            stops: [
                .init(color: centre, location: 0),
                .init(
                    color: centre.opacity(Layout.welcomeGlowShoulderLevel),
                    location: Layout.welcomeGlowShoulderLocation
                ),
                .init(color: Color.clear, location: 1),
            ],
            center: .center
        )
    }

    /// The Welcome brand column: the theme's hero gradient.
    var heroGradient: LinearGradient {
        LinearGradient(colors: [asset(.heroTop), asset(.heroBottom)], startPoint: .top, endPoint: .bottom)
    }

    /// The tree's indent guide lines (non-text decoration).
    var treeIndentGuide: Color {
        asset(.treeIndentGuide)
    }

    /// No fill (an inactive tab, a placeholder that keeps its size).
    var clear: Color {
        Color.clear
    }

    /// Toolbar-like bars (exit bar).
    static let barMaterial: Material = .bar
    /// The glass material of the shell: the rail, the sidebar and the shell around the floating panels (SwiftUI has no
    /// sidebar `Material`); `SidebarBackground` tints it. Provisional until `docs/design/floating-glass/spec.md`.
    static let sidebarMaterial: NSVisualEffectView.Material = .sidebar
    /// Opacity of `sidebarTint` over the material: a light tint (direction A, ADR 0029) that keeps the native
    /// vibrancy; `themes.py` `TINT_OPACITY` must match (the contrast guard measures the flattened sidebar).
    static let sidebarTintOpacity = 0.3

    /// The tint drawn over the sidebar material (`SidebarBackground`).
    var sidebarTint: Color {
        asset(.sidebarTint)
    }

    /// The shell's flat colour under Reduce Transparency (`SidebarBackground`).
    var shellBackground: Color {
        asset(.shellBackground)
    }

    // MARK: Selection

    /// A selected row while its list is focused (white text on it).
    var selectionFill: Color {
        asset(.selectionFill)
    }

    /// A selected row while its list is not focused (label text on it).
    var selectionUnfocused: Color {
        asset(.selectionUnfocused)
    }

    // MARK: Accent and tints

    /// The theme's accent (`<Theme>/AccentColor`). Window roots also set it as `.tint`, so focus rings and the
    /// controls that use the tint follow the theme. The active terminal tab's indicator line.
    var accent: Color {
        asset(.accentColor)
    }

    /// Soft accent fill (branch chip, hover).
    var accentSoft: Color {
        asset(.accentSoft)
    }

    /// The prominent button's fill (Welcome "Open Folder…"): white label ≥ 4.5:1 in light and dark.
    var primaryButtonFill: Color {
        asset(.primaryButtonFill)
    }

    /// The dot before a running terminal tab's title.
    var runningIndicator: Color {
        asset(.runningIndicator)
    }

    /// Error icons.
    var systemRed: Color {
        Color(nsColor: .systemRed)
    }

    /// Sun amber fill (↑↓ chip; Modified badges use it through `GitChangeStatus`).
    var sunFill: Color {
        asset(.sunFill)
    }

    /// Sun amber 1 pt stroke (merge/rebase banner).
    var sunStroke: Color {
        asset(.sunStroke)
    }

    // MARK: Banners

    var errorBannerBackground: Color {
        asset(.errorBannerBackground)
    }

    var errorBannerBorder: Color {
        asset(.errorBannerBorder)
    }

    var noticeBackground: Color {
        asset(.noticeBackground)
    }

    var gitOperationBannerBackground: Color {
        sunFill
    }

    var gitOperationBannerBorder: Color {
        sunStroke
    }

    var gitOperationText: Color {
        sunText
    }

    // MARK: Status badges

    /// Badge fill on a selected row (the letter then uses `onSelection`).
    var statusBadgeOnSelection: Color {
        asset(.statusBadgeOnSelection)
    }

    /// Badge fill for `status`.
    func statusBadgeBackground(_ status: GitChangeStatus) -> Color {
        asset(status.badgeBackgroundAsset)
    }

    /// Badge letter color for `status`.
    func statusBadgeText(_ status: GitChangeStatus) -> Color {
        asset(status.badgeTextAsset)
    }

    /// The asset color `name` of this palette's theme (a shared token falls back to the catalog root).
    func asset(_ name: ColorAssetName) -> Color {
        KiteTheme.color(name, theme: theme)
    }
}
