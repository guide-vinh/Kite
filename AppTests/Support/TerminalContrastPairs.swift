import AppKit
import CoreKit
@testable import Kite
import SwiftUI

/// The measured terminal pairs of every theme's terminal palette (computed from the theme assets via `KiteTheme`).
enum TerminalContrastPairs {
    static let slotNames = [
        "black", "red", "green", "yellow", "blue", "magenta", "cyan", "white",
        "brightBlack", "brightRed", "brightGreen", "brightYellow", "brightBlue", "brightMagenta", "brightCyan",
        "brightWhite",
    ]

    /// `theme`'s terminal palette resolved in `appearance`.
    static func theme(_ theme: ThemeID, _ appearance: NSAppearance.Name) -> TerminalTheme {
        let resolvedAppearance = NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()
        return KiteTheme.terminalTheme(for: theme, appearance: resolvedAppearance)
    }

    /// Kite Sky: the default theme's terminal assets resolved in the light appearance.
    static var light: TerminalTheme {
        theme(.kiteSky, .aqua)
    }

    /// Kite Night: the default theme's terminal assets resolved in the dark appearance.
    static var dark: TerminalTheme {
        theme(.kiteSky, .darkAqua)
    }

    /// Every theme's light palette, named "<theme> light".
    static var lightThemes: [(name: String, theme: TerminalTheme)] {
        ThemeID.allCases.map { ("\($0.rawValue) light", theme($0, .aqua)) }
    }

    /// Every theme's dark palette, named "<theme> dark".
    static var darkThemes: [(name: String, theme: TerminalTheme)] {
        ThemeID.allCases.map { ("\($0.rawValue) dark", theme($0, .darkAqua)) }
    }

    /// Every theme × light and dark.
    static var themes: [(name: String, theme: TerminalTheme)] {
        lightThemes + darkThemes
    }

    static func rgba(_ color: TerminalColor) -> RGBA {
        RGBA(red: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }

    static func background(_ theme: TerminalTheme) -> RGBA {
        rgba(theme.background)
    }

    static func ratio(_ color: TerminalColor, on theme: TerminalTheme) -> Double {
        WCAGContrast.ratio(foreground: rgba(color), layers: [background(theme)])
    }

    /// SGR 2 text in `color`, as SwiftTerm 1.19.0 draws it on the theme background.
    static func dimRatio(_ color: TerminalColor, on theme: TerminalTheme) -> Double {
        let dim = WCAGContrast.swiftTermDim(rgba(color), on: background(theme))
        return WCAGContrast.ratio(dim, background(theme))
    }

    /// The best any dim text can do on this background: black (light) or white (dark), dimmed.
    static func dimCeiling(on theme: TerminalTheme) -> Double {
        let bg = background(theme)
        let extreme = WCAGContrast.relativeLuminance(bg) > 0.5 ? RGBA(hex: 0x000000) : RGBA(hex: 0xFFFFFF)
        return WCAGContrast.ratio(WCAGContrast.swiftTermDim(extreme, on: bg), bg)
    }

    /// Foreground over the translucent selection fill.
    static func selectionRatio(_ theme: TerminalTheme) -> Double {
        WCAGContrast.ratio(foreground: rgba(theme.foreground), layers: [background(theme), rgba(theme.selection)])
    }

    /// The character under the block cursor: drawn in the background color on the cursor fill.
    static func cursorTextRatio(_ theme: TerminalTheme) -> Double {
        WCAGContrast.ratio(rgba(theme.background), rgba(theme.cursor))
    }

    /// The lowest of the four asserted terminal pairs (fg, fg on selection, cursor text, cursor on bg); the
    /// `themes.json` "term" group.
    static func terminalGroupMinimum(_ theme: TerminalTheme) -> Double {
        min(
            ratio(theme.foreground, on: theme),
            selectionRatio(theme),
            cursorTextRatio(theme),
            ratio(theme.cursor, on: theme)
        )
    }

    static func lowestANSI(_ theme: TerminalTheme) -> Double {
        theme.ansi.colors.map { ratio($0, on: theme) }.min() ?? 0
    }

    static func lowestDimANSI(_ theme: TerminalTheme) -> Double {
        theme.ansi.colors.map { dimRatio($0, on: theme) }.min() ?? 0
    }

    /// The measured table rows of one theme (light and dark columns).
    static func tableLines(for themeID: ThemeID) -> [String] {
        let light = theme(themeID, .aqua)
        let dark = theme(themeID, .darkAqua)
        func row(_ name: String, _ threshold: String, _ value: (TerminalTheme) -> Double) -> String {
            "| \(name) | \(threshold) | \(WCAGContrast.format(value(light))) | "
                + "\(WCAGContrast.format(value(dark))) |"
        }
        var lines = [
            row("Terminal default fg on bg", "7") { ratio($0.foreground, on: $0) },
            row("Terminal fg on selection", "4.5", selectionRatio),
            row("Terminal cursor text on cursor", "4.5", cursorTextRatio),
            row("Terminal cursor on bg", "3") { ratio($0.cursor, on: $0) },
            row("Terminal dim default fg on bg", "4.5 dark / 3 light (approved)") { dimRatio($0.foreground, on: $0) },
            row("Terminal dim ceiling (SwiftTerm 50 % blend)", "—", dimCeiling),
        ]
        for (index, name) in slotNames.enumerated() {
            lines.append(row("ANSI \(name) on bg", "7") { ratio($0.ansi.colors[index], on: $0) })
        }
        for (index, name) in slotNames.enumerated() {
            lines.append(row("ANSI \(name) dim on bg (measured only)", "—") { dimRatio($0.ansi.colors[index], on: $0) })
        }
        return lines
    }
}
