import AppKit
@testable import Kite

/// One foreground/background pair the UI actually draws, with its WCAG threshold.
struct ContrastPair {
    let name: String
    let threshold: Double
    /// The foreground and the stacked backdrop layers (bottom first) for an appearance.
    let colors: @MainActor (NSAppearance.Name) throws -> (foreground: RGBA, layers: [RGBA])

    @MainActor
    func ratio(in appearance: NSAppearance.Name) throws -> Double {
        let (foreground, layers) = try colors(appearance)
        return WCAGContrast.ratio(foreground: foreground, layers: layers)
    }
}

/// Every text and meaningful-glyph pair of the app chrome. Backdrops: the sidebar, bars and the Welcome recents column
/// by the sidebar material approximation over `windowBackgroundColor`, the main area by
/// `textBackgroundColor`, the focused selection by `selectedContentBackgroundColor`, the terminal surface by the
/// Kite theme background.
@MainActor
enum UIContrastPairs {
    typealias Resolver = AppearanceColorResolver

    static func system(_ color: NSColor, _ appearance: NSAppearance.Name) throws -> RGBA {
        try Resolver.resolve(color, in: appearance)
    }

    /// The sidebar / bar material: the design's approximation (#F2F1F4E6 light, #262628E6 dark) over the window
    /// background. Darker than the bare window background in light mode, so the stricter backdrop.
    static func sidebar(_ appearance: NSAppearance.Name) throws -> RGBA {
        let material = appearance == .darkAqua ? RGBA(hex: 0x262628, alpha: 0.9) : RGBA(hex: 0xF2F1F4, alpha: 0.9)
        return try WCAGContrast.flatten([system(.windowBackgroundColor, appearance), material])
    }

    static func secondary(_ appearance: NSAppearance.Name) throws -> RGBA {
        try Resolver.asset(.secondaryLabel, in: appearance)
    }

    static func main(_ appearance: NSAppearance.Name) throws -> RGBA {
        try system(.textBackgroundColor, appearance)
    }

    static func terminal(_ appearance: NSAppearance.Name) throws -> RGBA {
        try Resolver.asset(.terminalBackground, in: appearance)
    }

    static func pair(
        _ name: String,
        _ threshold: Double,
        _ colors: @escaping @MainActor (NSAppearance.Name) throws -> (RGBA, [RGBA])
    ) -> ContrastPair {
        ContrastPair(name: name, threshold: threshold) { appearance in
            let (foreground, layers) = try colors(appearance)
            return (foreground, layers)
        }
    }

    static var all: [ContrastPair] {
        textPairs + bannerPairs + badgePairs + glyphPairs
    }

    /// Decoration measured for the record but not asserted (WCAG sets no minimum for non-informative lines).
    static var decorationPairs: [ContrastPair] {
        [
            pair("Tree indent guide on sidebar (decoration, measured only)", 0) {
                try (Resolver.asset(.treeIndentGuide, in: $0), [sidebar($0)])
            },
            pair("Unfocused selection fill on sidebar (native grey, measured only)", 0) {
                try (system(.unemphasizedSelectedContentBackgroundColor, $0), [sidebar($0)])
            },
        ]
    }

    static var textPairs: [ContrastPair] {
        [
            pair("Tree / change-row name (label on sidebar)", WCAGContrast.text) {
                try (system(.labelColor, $0), [sidebar($0)])
            },
            pair("Section header, folder hint, chevron (secondary on sidebar)", WCAGContrast.text) {
                try (secondary($0), [sidebar($0)])
            },
            pair("Selected row text (white on selection)", WCAGContrast.text) {
                try (system(.alternateSelectedControlTextColor, $0), [system(.selectedContentBackgroundColor, $0)])
            },
            pair("Selected row text, unfocused list (label on unemphasized selection)", WCAGContrast.text) {
                try (system(.labelColor, $0), [sidebar($0), system(.unemphasizedSelectedContentBackgroundColor, $0)])
            },
            pair("Get Info name, values (label on main)", WCAGContrast.text) {
                try (system(.labelColor, $0), [main($0)])
            },
            pair("Get Info path, keys (secondary on main)", WCAGContrast.text) {
                try (secondary($0), [main($0)])
            },
            pair("Branch accessory, inactive tab title (secondary on bar)", WCAGContrast.text) {
                try (secondary($0), [sidebar($0)])
            },
            pair("Active tab title (label on terminal surface)", WCAGContrast.text) {
                try (system(.labelColor, $0), [terminal($0)])
            },
            pair("Terminal states, exit bar (secondary on terminal surface)", WCAGContrast.text) {
                try (secondary($0), [terminal($0)])
            },
            pair("Welcome subtitle, ⌘O hint (secondary on control background)", WCAGContrast.text) {
                try (secondary($0), [system(.controlBackgroundColor, $0)])
            },
            pair("Section count (label on count capsule on sidebar)", WCAGContrast.text) {
                try (system(.labelColor, $0), [sidebar($0), system(.quaternarySystemFill, $0)])
            },
            pair("Open Folder… label (white on primary button fill)", WCAGContrast.text) {
                try (system(.alternateSelectedControlTextColor, $0), [Resolver.asset(.primaryButtonFill, in: $0)])
            },
        ]
    }

    static var bannerPairs: [ContrastPair] {
        [
            pair("Error banner text (label on banner fill)", WCAGContrast.text) {
                try (system(.labelColor, $0), [main($0), Resolver.asset(.errorBannerBackground, in: $0)])
            },
            pair("Fallback notice text (label on notice fill)", WCAGContrast.text) {
                try (system(.labelColor, $0), [terminal($0), Resolver.asset(.noticeBackground, in: $0)])
            },
            pair("Merge/rebase banner text (on its fill)", WCAGContrast.text) {
                try (
                    Resolver.asset(.gitOperationText, in: $0),
                    [sidebar($0), Resolver.asset(.gitOperationBannerBackground, in: $0)]
                )
            },
        ]
    }

    static var badgePairs: [ContrastPair] {
        GitChangeStatus.allCases.map { status in
            pair("Badge \(status.badgeLetter) letter on its fill", WCAGContrast.text) {
                try (
                    Resolver.asset(status.badgeTextAsset, in: $0),
                    [sidebar($0), Resolver.asset(status.badgeBackgroundAsset, in: $0)]
                )
            }
        } + [
            pair("Badge letter on a selected row", WCAGContrast.text) {
                try (
                    system(.alternateSelectedControlTextColor, $0),
                    [system(.selectedContentBackgroundColor, $0), Resolver.asset(.statusBadgeOnSelection, in: $0)]
                )
            },
        ]
    }

    static var glyphPairs: [ContrastPair] {
        [
            pair("Folder glyph (accent on sidebar)", WCAGContrast.nonText) {
                try (system(.controlAccentColor, $0), [sidebar($0)])
            },
            pair("Folder symbol (Kite AccentColor asset on sidebar)", WCAGContrast.nonText) {
                try (Resolver.asset(.accentColor, in: $0), [sidebar($0)])
            },
            pair("Active tab indicator (accent on terminal surface)", WCAGContrast.nonText) {
                try (system(.controlAccentColor, $0), [terminal($0)])
            },
            pair("Active tab indicator (Kite AccentColor asset on terminal surface)", WCAGContrast.nonText) {
                try (Resolver.asset(.accentColor, in: $0), [terminal($0)])
            },
            pair("Running-tab dot (on bar)", WCAGContrast.nonText) {
                try (Resolver.asset(.runningIndicator, in: $0), [sidebar($0)])
            },
            pair("Running-tab dot (on active tab)", WCAGContrast.nonText) {
                try (Resolver.asset(.runningIndicator, in: $0), [terminal($0)])
            },
        ]
    }
}
