import AppKit
@testable import Kite

/// One foreground/background pair the UI actually draws, with its WCAG threshold.
struct ContrastPair {
    let name: String
    let threshold: Double
    /// The foreground and the stacked backdrop layers (bottom first) for a theme in an appearance.
    let colors: @MainActor (ContrastScope) throws -> (foreground: RGBA, layers: [RGBA])

    @MainActor
    func ratio(in scope: ContrastScope) throws -> Double {
        let (foreground, layers) = try colors(scope)
        return WCAGContrast.ratio(foreground: foreground, layers: layers)
    }
}

/// Every text, meaningful-glyph and selection pair of the app chrome (any theme), on the surfaces of
/// `UIContrastBackdrops` (sidebar = material + SidebarTint, main = ContentBackground, card, tab strip, hero,
/// terminal surface).
@MainActor
enum UIContrastPairs {
    typealias Surface = UIContrastBackdrops

    static func pair(
        _ name: String,
        _ threshold: Double,
        _ colors: @escaping @MainActor (ContrastScope) throws -> (RGBA, [RGBA])
    ) -> ContrastPair {
        ContrastPair(name: name, threshold: threshold) { scope in
            let (foreground, layers) = try colors(scope)
            return (foreground, layers)
        }
    }

    static var all: [ContrastPair] {
        textPairs + surfaceTextPairs + accentPairs + bannerPairs + badgePairs + glyphPairs + selectionPairs
            + SettingsContrastPairs.all + SearchContrastPairs.all + GitContrastPairs.all
            + ProjectSwitcherContrastPairs.all
    }

    /// The letter on a focused selected row: white on the selection fill (`themes.json` "White on SelectionFill /
    /// button"). This guard asserts it at 4.5 in every theme; High Contrast's 7:1 list leaves it out (as before the
    /// badge fills were removed).
    static let selectedRowBadgeName = "Badge letter on a selected row"
    /// Welcome's missing folder's name, on the card's `ContentBackground` and on the hovered row's plate (F13).
    static let welcomeMissingNameName = "Welcome missing folder's name (secondary on content)"
    static let welcomeMissingNameHighlightedName = "Welcome missing folder's name, highlighted (secondary on card)"

    /// High Contrast's design target (`themes.json` `text: 7.0`): every text pair except the selected-row badge, plus
    /// the project rail's text pairs and the white initials on every avatar fill (no exemption, brief 28 F2).
    static var highContrastTextPairs: [ContrastPair] {
        let rail = ProjectRailContrastPairs.textPairs + ProjectRailContrastPairs.avatarPairs
        return all.filter { $0.threshold == WCAGContrast.text && $0.name != selectedRowBadgeName } + rail
    }

    /// Decoration measured for the record but not asserted (WCAG sets no minimum for non-informative lines).
    static var decorationPairs: [ContrastPair] {
        [
            pair("Tree indent guide on sidebar (decoration, measured only)", 0) {
                try (Surface.asset(.treeIndentGuide, $0), [Surface.sidebar($0)])
            },
            pair("Separator on main (decoration, measured only)", 0) {
                try (Surface.asset(.separator, $0), [Surface.main($0)])
            },
            pair("Sun stroke on sidebar (merge banner edge, measured only)", 0) {
                try (Surface.asset(.sunStroke, $0), [Surface.sidebar($0)])
            },
            pair("Focused selection fill vs sidebar (measured only; white text is asserted)", 0) {
                try (Surface.asset(.selectionFill, $0), [Surface.sidebar($0)])
            },
        ]
    }

    /// Unfocused selection: the fill must be visible against the sidebar, and the row's text readable on it.
    static var selectionPairs: [ContrastPair] {
        [
            pair("Unfocused selection fill vs sidebar", WCAGContrast.unfocusedSelection) {
                try (Surface.asset(.selectionUnfocused, $0), [Surface.sidebar($0)])
            },
            pair("Selected row text, unfocused list (label on SelectionUnfocused)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.sidebar($0), Surface.asset(.selectionUnfocused, $0)])
            },
            pair("Chevron on an unfocused selection (secondary on SelectionUnfocused)", WCAGContrast.nonText) {
                try (Surface.secondary($0), [Surface.sidebar($0), Surface.asset(.selectionUnfocused, $0)])
            },
            pair("Selected row text, focused list (white on SelectionFill)", WCAGContrast.text) {
                try (Surface.onSelection($0), [Surface.asset(.selectionFill, $0)])
            },
        ]
    }

    static var textPairs: [ContrastPair] {
        [
            pair("Tree / change-row name (label on sidebar)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.sidebar($0)])
            },
            pair("Section header, folder hint, chevron (secondary on sidebar)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.sidebar($0)])
            },
            pair("Get Info name, values (label on main)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.main($0)])
            },
            pair("Get Info path, keys (secondary on main)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.main($0)])
            },
            pair("Get Info card values (label on card)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.card($0)])
            },
            pair("Get Info card keys (secondary on card)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.card($0)])
            },
            pair("Open Folder… label (white on primary button fill)", WCAGContrast.text) {
                try (Surface.onSelection($0), [Surface.asset(.primaryButtonFill, $0)])
            },
        ]
    }

    /// Text on the tab strip, the terminal surface, the Welcome hero gradient (both ends) and the recents column.
    static var surfaceTextPairs: [ContrastPair] {
        [
            pair("Branch accessory, inactive tab title (secondary on tab strip)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.tabStrip($0)])
            },
            pair("Active tab title (label on tab strip)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.tabStrip($0)])
            },
            pair("Recent project name, path on the highlighted row (secondary on card)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.card($0)])
            },
            pair("Welcome title over the icon glow (label on accent glow on hero top)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.heroTop($0), Surface.heroGlow($0)])
            },
            pair("Welcome subtitle over the icon glow (secondary on accent glow on hero top)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.heroTop($0), Surface.heroGlow($0)])
            },
            pair("Terminal states, exit bar (secondary on terminal surface)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.terminal($0)])
            },
            pair("Welcome title (label on hero top)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.heroTop($0)])
            },
            pair("Welcome subtitle, ⌘O hint (secondary on hero top)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.heroTop($0)])
            },
            pair("Welcome subtitle, ⌘O hint (secondary on hero bottom)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.heroBottom($0)])
            },
            pair("Recent project path (secondary on content)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.main($0)])
            },
            pair(welcomeMissingNameName, WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.main($0)])
            },
            pair(welcomeMissingNameHighlightedName, WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.main($0), Surface.card($0)])
            },
        ]
    }

    /// The accent as text and the sun amber pairs.
    static var accentPairs: [ContrastPair] {
        [
            pair("Branch name (AccentText on sidebar)", WCAGContrast.text) {
                try (Surface.asset(.accentText, $0), [Surface.sidebar($0)])
            },
            pair("Branch chip (AccentText on AccentSoft on sidebar)", WCAGContrast.text) {
                try (Surface.asset(.accentText, $0), [Surface.sidebar($0), Surface.asset(.accentSoft, $0)])
            },
            pair("Branch accessory name (AccentText on tab strip)", WCAGContrast.text) {
                try (Surface.asset(.accentText, $0), [Surface.tabStrip($0)])
            },
            pair("↑↓ chip (SunText on SunFill on sidebar)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), [Surface.sidebar($0), Surface.asset(.sunFill, $0)])
            },
            pair("↑↓ chip (SunText on SunFill on tab strip)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), [Surface.tabStrip($0), Surface.asset(.sunFill, $0)])
            },
            pair("Folder not found (SunText on content)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), [Surface.main($0)])
            },
        ]
    }

    static var bannerPairs: [ContrastPair] {
        [
            pair("Error banner text (label on banner fill)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.main($0), Surface.asset(.errorBannerBackground, $0)])
            },
            pair("Fallback notice text (label on notice fill)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.terminal($0), Surface.asset(.noticeBackground, $0)])
            },
            pair("Merge/rebase banner text (SunText on SunFill on sidebar)", WCAGContrast.text) {
                try (Surface.asset(.sunText, $0), [Surface.sidebar($0), Surface.asset(.sunFill, $0)])
            },
        ]
    }

    /// The status letters as drawn (piece C): bare on the sidebar (the whole glass set is in
    /// `FloatingGlassContrastPairs`), the conflict letter on its plate, and white letters on a focused selection.
    static var badgePairs: [ContrastPair] {
        GitChangeStatus.allCases.map { status in
            pair("Badge \(status.badgeLetter) letter on its fill", WCAGContrast.text) { scope in
                let plate = try status.letterPlateAsset.map { try Surface.asset($0, scope) }
                let layers = try [Surface.sidebar(scope)] + [plate].compactMap(\.self)
                return try (Surface.asset(status.badgeTextAsset, scope), layers)
            }
        } + [
            pair(selectedRowBadgeName, WCAGContrast.text) {
                try (Surface.onSelection($0), [Surface.asset(.selectionFill, $0)])
            },
        ]
    }

    /// The tree's folder glyph as drawn: the `folder.fill` symbol in the folder tint role (`FileSymbolTint.folder`,
    /// the theme's `AccentColor`; Floating Glass spec §7). Not the system `controlAccentColor`, which does not follow
    /// the theme.
    static let folderGlyphName = "Folder glyph (folder.fill, AccentColor on sidebar)"
    /// The active terminal tab's 2 pt line as drawn: `palette.accent`, the theme's `AccentColor` asset.
    static let activeTabIndicatorName = "Active tab indicator (theme AccentColor on tab strip)"

    static var glyphPairs: [ContrastPair] {
        [
            pair(folderGlyphName, WCAGContrast.nonText) {
                try (Surface.asset(FileSymbolTint.folder.asset, $0), [Surface.sidebar($0)])
            },
            pair("Theme AccentColor on sidebar (accent-tinted glyphs and controls)", WCAGContrast.nonText) {
                try (Surface.asset(.accentColor, $0), [Surface.sidebar($0)])
            },
            pair(activeTabIndicatorName, WCAGContrast.nonText) {
                try (Surface.asset(.accentColor, $0), [Surface.tabStrip($0)])
            },
            pair("Running-tab dot (on tab strip)", WCAGContrast.nonText) {
                try (Surface.asset(.runningIndicator, $0), [Surface.tabStrip($0)])
            },
        ]
    }
}
