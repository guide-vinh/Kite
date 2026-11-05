import AppKit
@testable import Kite

/// The surfaces the contrast guard measures on, resolved for a theme in an appearance (`ContrastScope`). The sidebar
/// is the design's material approximation over `windowBackgroundColor` with the theme's `SidebarTint` layer on top at
/// the app's opacity (`Palette.sidebarTintOpacity`), as `ShellGlassBackground` draws it.
@MainActor
enum UIContrastBackdrops {
    typealias Resolver = AppearanceColorResolver

    static func system(_ color: NSColor, _ scope: ContrastScope) throws -> RGBA {
        try Resolver.resolve(color, in: scope.appearance)
    }

    static func asset(_ name: ColorAssetName, _ scope: ContrastScope) throws -> RGBA {
        try Resolver.asset(name, theme: scope.theme, in: scope.appearance)
    }

    /// The sidebar material approximation (#F2F1F4E6 light, #262628E6 dark) over the window background.
    static func material(_ scope: ContrastScope) throws -> RGBA {
        let material = scope.isDark ? RGBA(hex: 0x262628, alpha: 0.9) : RGBA(hex: 0xF2F1F4, alpha: 0.9)
        return try WCAGContrast.flatten([system(.windowBackgroundColor, scope), material])
    }

    /// The sidebar: material + `SidebarTint` at `Palette.sidebarTintOpacity`.
    static func sidebar(_ scope: ContrastScope) throws -> RGBA {
        var tint = try asset(.sidebarTint, scope)
        tint.alpha *= Palette.sidebarTintOpacity
        return try WCAGContrast.flatten([material(scope), tint])
    }

    static func main(_ scope: ContrastScope) throws -> RGBA {
        try asset(.contentBackground, scope)
    }

    static func card(_ scope: ContrastScope) throws -> RGBA {
        try asset(.cardBackground, scope)
    }

    static func tabStrip(_ scope: ContrastScope) throws -> RGBA {
        try asset(.tabStripBackground, scope)
    }

    static func terminal(_ scope: ContrastScope) throws -> RGBA {
        try asset(.terminalBackground, scope)
    }

    static func heroTop(_ scope: ContrastScope) throws -> RGBA {
        try asset(.heroTop, scope)
    }

    /// The glow centre behind the Welcome icon: the theme's `AccentColor` asset at the appearance's glow opacity
    /// (`KiteTheme.heroGlowOpacity(isDark:)`: `Layout.welcomeGlowOpacity` light, `welcomeGlowOpacityDark` dark).
    static func heroGlow(_ scope: ContrastScope) throws -> RGBA {
        var glow = try asset(.accentColor, scope)
        glow.alpha *= KiteTheme.heroGlowOpacity(isDark: scope.isDark)
        return glow
    }

    static func heroBottom(_ scope: ContrastScope) throws -> RGBA {
        try asset(.heroBottom, scope)
    }

    static func label(_ scope: ContrastScope) throws -> RGBA {
        try asset(.label, scope)
    }

    static func secondary(_ scope: ContrastScope) throws -> RGBA {
        try asset(.secondaryLabel, scope)
    }

    /// Text on a focused selection (white).
    static func onSelection(_ scope: ContrastScope) throws -> RGBA {
        try system(.alternateSelectedControlTextColor, scope)
    }
}
