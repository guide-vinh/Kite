import AppKit
import CoreKit
import SwiftUI

/// The Kite theme: the one mapping from the asset catalog (`Assets.xcassets`, light and dark values) to the colours
/// the UI and the terminal draw. Every Kite colour is a named asset (`ColorAssetName`); each built-in theme
/// (`ThemeID`) is a namespaced folder of colorsets generated from `docs/design/themes/themes.json` (ADR 0024), so a
/// palette change means regenerating colorset JSON only — no Swift changes. Views read colours through `Palette`;
/// terminal sessions get a CoreKit `TerminalTheme` built here for a theme and the effective appearance.
///
/// Lookup: a themed token is `"<namespace>/<Token>"` only; a shared token is the theme's override
/// `"<namespace>/<Token>"` if it has one, else the root `"<Token>"`.
enum KiteTheme {
    /// Asset colours are 8-bit per channel; resolved components are rounded to that grid so a theme compares equal
    /// across resolutions.
    private static let channelSteps = 255.0
    /// The theme of the lookups that take no theme (the default theme until the setting is wired in).
    private static let defaultTheme = AppSettings.appTheme.defaultValue

    /// The asset colour `name` of the default theme as a SwiftUI colour (follows light/dark).
    static func color(_ name: ColorAssetName) -> Color {
        color(name, theme: defaultTheme)
    }

    /// The asset colour `name` of `theme` as a SwiftUI colour (follows light/dark).
    static func color(_ name: ColorAssetName, theme: ThemeID) -> Color {
        Color(nsColor: nsColor(name, theme: theme))
    }

    /// The asset colour `name` of the default theme as a dynamic `NSColor` (follows light/dark).
    static func nsColor(_ name: ColorAssetName) -> NSColor {
        nsColor(name, theme: defaultTheme)
    }

    /// The asset colour `name` of `theme` as a dynamic `NSColor` (follows light/dark).
    static func nsColor(_ name: ColorAssetName, theme: ThemeID) -> NSColor {
        for assetName in assetNames(name, theme: theme) {
            if let color = NSColor(named: assetName) {
                return color
            }
        }
        // Every `ColorAssetName` is checked to exist in every theme and both appearances (`PaletteTests`); this is a
        // build error.
        assertionFailure("Missing colour asset \(name.rawValue) for theme \(theme.rawValue)")
        return .textColor
    }

    /// The asset names tried for `name` in `theme`, in lookup order.
    static func assetNames(_ name: ColorAssetName, theme: ThemeID) -> [String] {
        let namespaced = namespacedAssetName(name, theme: theme)
        return name.isThemed ? [namespaced] : [namespaced, name.rawValue]
    }

    /// `"<namespace>/<Token>"`: the asset name of `name` inside `theme`'s folder.
    static func namespacedAssetName(_ name: ColorAssetName, theme: ThemeID) -> String {
        "\(theme.assetNamespace)/\(name.rawValue)"
    }

    /// The centre of the Welcome icon glow: `theme`'s `AccentColor` asset at `heroGlowOpacity(isDark:)` of the
    /// appearance it is drawn in.
    static func heroGlowCentre(theme: ThemeID) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            var accent = nsColor(.accentColor, theme: theme)
            appearance.performAsCurrentDrawingAppearance {
                accent = nsColor(.accentColor, theme: theme).usingColorSpace(.sRGB) ?? accent
            }
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return accent.withAlphaComponent(accent.alphaComponent * heroGlowOpacity(isDark: isDark))
        })
    }

    /// The glow's centre opacity: stronger in dark mode, so the blue glow reads on navy.
    static func heroGlowOpacity(isDark: Bool) -> Double {
        isDark ? Layout.welcomeGlowOpacityDark : Layout.welcomeGlowOpacity
    }

    /// The default theme's terminal palette (Kite Sky light / Kite Night dark), resolved for `colorScheme`.
    static func terminalTheme(for colorScheme: ColorScheme) -> TerminalTheme {
        terminalTheme(for: defaultTheme, colorScheme: colorScheme)
    }

    /// `theme`'s terminal palette resolved for `colorScheme` (the light or dark appearance of the window).
    static func terminalTheme(for theme: ThemeID, colorScheme: ColorScheme) -> TerminalTheme {
        let name: NSAppearance.Name = colorScheme == .dark ? .darkAqua : .aqua
        return terminalTheme(for: theme, appearance: NSAppearance(named: name) ?? NSAppearance.currentDrawing())
    }

    /// The default theme's terminal palette with every colour resolved under `appearance`, in sRGB.
    static func terminalTheme(for appearance: NSAppearance) -> TerminalTheme {
        terminalTheme(for: defaultTheme, appearance: appearance)
    }

    /// `theme`'s terminal palette with every colour resolved under `appearance` and converted to sRGB.
    static func terminalTheme(for theme: ThemeID, appearance: NSAppearance) -> TerminalTheme {
        var terminalTheme: TerminalTheme?
        appearance.performAsCurrentDrawingAppearance {
            terminalTheme = makeTerminalTheme(theme)
        }
        // `performAsCurrentDrawingAppearance` runs its block synchronously, so `terminalTheme` is always set here.
        return terminalTheme ?? makeTerminalTheme(theme)
    }

    /// Builds `theme`'s terminal palette in the current drawing appearance.
    private static func makeTerminalTheme(_ theme: ThemeID) -> TerminalTheme {
        let terminalColor = { (name: ColorAssetName) in Self.terminalColor(name, theme: theme) }
        let ansi = ColorAssetName.terminalANSI.map(terminalColor)
        return TerminalTheme(
            foreground: terminalColor(.terminalForeground),
            background: terminalColor(.terminalBackground),
            cursor: terminalColor(.terminalCursor),
            selection: terminalColor(.terminalSelection),
            ansi: TerminalANSIPalette(
                black: ansi[0], red: ansi[1], green: ansi[2], yellow: ansi[3],
                blue: ansi[4], magenta: ansi[5], cyan: ansi[6], white: ansi[7],
                brightBlack: ansi[8], brightRed: ansi[9], brightGreen: ansi[10], brightYellow: ansi[11],
                brightBlue: ansi[12], brightMagenta: ansi[13], brightCyan: ansi[14], brightWhite: ansi[15]
            ),
            // The find bar of Kite's own engine is the level-3 card (round 3), as the popups.
            findBar: TerminalFindBarColors(
                fill: terminalColor(.contentBackground), stroke: terminalColor(.panelStroke),
                contactShadow: terminalColor(.chipShadow), ambientShadow: terminalColor(.overlayShadow),
                secondaryText: terminalColor(.secondaryLabel)
            )
        )
    }

    /// The asset `name` of `theme` in the current drawing appearance, in sRGB (also the editor's colours,
    /// `EditorPaletteMapping`).
    static func terminalColor(_ name: ColorAssetName, theme: ThemeID) -> TerminalColor {
        let resolved = nsColor(name, theme: theme).usingColorSpace(.sRGB) ?? NSColor.textColor.usingColorSpace(.sRGB)
        guard let srgb = resolved else {
            // Unreachable: catalog colours are sRGB and `textColor` converts to sRGB.
            assertionFailure("Colour asset \(name.rawValue) has no sRGB representation")
            return TerminalColor(red: 0, green: 0, blue: 0)
        }
        return TerminalColor(
            red: quantized(srgb.redComponent),
            green: quantized(srgb.greenComponent),
            blue: quantized(srgb.blueComponent),
            alpha: Double(srgb.alphaComponent)
        )
    }

    private static func quantized(_ component: CGFloat) -> Double {
        (Double(component) * channelSteps).rounded() / channelSteps
    }
}
