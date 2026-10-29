import AppKit
@testable import Kite

/// The Kite Sky surfaces the contrast guard measures on, resolved for an appearance. The sidebar is the design's
/// material approximation over `windowBackgroundColor` with the `SidebarTint` layer on top at the app's opacity
/// (`Palette.sidebarTintOpacity`), as `SidebarBackground` draws it.
@MainActor
enum UIContrastBackdrops {
    typealias Resolver = AppearanceColorResolver

    static func system(_ color: NSColor, _ appearance: NSAppearance.Name) throws -> RGBA {
        try Resolver.resolve(color, in: appearance)
    }

    static func asset(_ name: ColorAssetName, _ appearance: NSAppearance.Name) throws -> RGBA {
        try Resolver.asset(name, in: appearance)
    }

    /// The sidebar material approximation (#F2F1F4E6 light, #262628E6 dark) over the window background.
    static func material(_ appearance: NSAppearance.Name) throws -> RGBA {
        let material = appearance == .darkAqua ? RGBA(hex: 0x262628, alpha: 0.9) : RGBA(hex: 0xF2F1F4, alpha: 0.9)
        return try WCAGContrast.flatten([system(.windowBackgroundColor, appearance), material])
    }

    /// The sidebar: material + `SidebarTint` at `Palette.sidebarTintOpacity`.
    static func sidebar(_ appearance: NSAppearance.Name) throws -> RGBA {
        var tint = try asset(.sidebarTint, appearance)
        tint.alpha *= Palette.sidebarTintOpacity
        return try WCAGContrast.flatten([material(appearance), tint])
    }

    static func main(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.contentBackground, appearance)
    }

    static func card(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.cardBackground, appearance)
    }

    static func tabStrip(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.tabStripBackground, appearance)
    }

    static func terminal(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.terminalBackground, appearance)
    }

    static func heroTop(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.heroTop, appearance)
    }

    /// The glow centre behind the Welcome icon: the `AccentColor` asset at the appearance's glow opacity
    /// (`KiteTheme.heroGlowOpacity(isDark:)`: `Layout.welcomeGlowOpacity` light, `welcomeGlowOpacityDark` dark).
    static func heroGlow(_ appearance: NSAppearance.Name) throws -> RGBA {
        var glow = try asset(.accentColor, appearance)
        glow.alpha *= KiteTheme.heroGlowOpacity(isDark: appearance == .darkAqua)
        return glow
    }

    static func heroBottom(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.heroBottom, appearance)
    }

    static func label(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.label, appearance)
    }

    static func secondary(_ appearance: NSAppearance.Name) throws -> RGBA {
        try asset(.secondaryLabel, appearance)
    }

    /// Text on a focused selection (white).
    static func onSelection(_ appearance: NSAppearance.Name) throws -> RGBA {
        try system(.alternateSelectedControlTextColor, appearance)
    }
}
