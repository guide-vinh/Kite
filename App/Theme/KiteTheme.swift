import AppKit
import CoreKit
import SwiftUI

/// The Kite theme: the one mapping from the asset catalog (`Assets.xcassets`, light and dark values) to the colours
/// the UI and the terminal draw. Every Kite colour is a named asset (`ColorAssetName`), so swapping the theme means
/// editing colorset JSON only — no Swift changes. Views read colours through `Palette`; terminal sessions get a
/// CoreKit `TerminalTheme` built here for the effective appearance.
enum KiteTheme {
    /// Asset colours are 8-bit per channel; resolved components are rounded to that grid so a theme compares equal
    /// across resolutions.
    private static let channelSteps = 255.0

    /// The asset colour `name` as a SwiftUI colour (follows light/dark).
    static func color(_ name: ColorAssetName) -> Color {
        Color(nsColor: nsColor(name))
    }

    /// The asset colour `name` as a dynamic `NSColor` (follows light/dark).
    static func nsColor(_ name: ColorAssetName) -> NSColor {
        guard let color = NSColor(named: name.rawValue) else {
            // Every `ColorAssetName` is checked to exist in both appearances (`PaletteTests`); this is a build error.
            assertionFailure("Missing colour asset \(name.rawValue)")
            return .textColor
        }
        return color
    }

    /// The centre of the Welcome icon glow: the `AccentColor` asset at `heroGlowOpacity(isDark:)` of the appearance
    /// it is drawn in.
    static let heroGlowCentre = Color(nsColor: NSColor(name: nil) { appearance in
        var accent = nsColor(.accentColor)
        appearance.performAsCurrentDrawingAppearance {
            accent = nsColor(.accentColor).usingColorSpace(.sRGB) ?? accent
        }
        let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return accent.withAlphaComponent(accent.alphaComponent * heroGlowOpacity(isDark: isDark))
    })

    /// The glow's centre opacity: stronger in dark mode, so the blue glow reads on navy.
    static func heroGlowOpacity(isDark: Bool) -> Double {
        isDark ? Layout.welcomeGlowOpacityDark : Layout.welcomeGlowOpacity
    }

    /// Kite Sky (light) or Kite Night (dark), from the terminal assets resolved for `colorScheme`.
    static func terminalTheme(for colorScheme: ColorScheme) -> TerminalTheme {
        let name: NSAppearance.Name = colorScheme == .dark ? .darkAqua : .aqua
        return terminalTheme(for: NSAppearance(named: name) ?? NSAppearance.currentDrawing())
    }

    /// The terminal theme with every colour resolved under `appearance` and converted to sRGB.
    static func terminalTheme(for appearance: NSAppearance) -> TerminalTheme {
        var theme: TerminalTheme?
        appearance.performAsCurrentDrawingAppearance {
            theme = makeTerminalTheme()
        }
        // `performAsCurrentDrawingAppearance` runs its block synchronously, so `theme` is always set here.
        return theme ?? makeTerminalTheme()
    }

    /// Builds the theme in the current drawing appearance.
    private static func makeTerminalTheme() -> TerminalTheme {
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
            )
        )
    }

    /// The asset `name` in the current drawing appearance, in sRGB.
    private static func terminalColor(_ name: ColorAssetName) -> TerminalColor {
        let resolved = nsColor(name).usingColorSpace(.sRGB) ?? NSColor.textColor.usingColorSpace(.sRGB)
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
