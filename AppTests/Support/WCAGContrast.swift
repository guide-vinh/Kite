import Foundation

/// An sRGB color with straight (non-premultiplied) components in `0...1`.
struct RGBA: Equatable, CustomStringConvertible {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double = 1

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    var description: String {
        let channels = [red, green, blue].map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
        return alpha < 1 ? "#\(channels)@\(String(format: "%.2f", alpha))" : "#\(channels)"
    }
}

/// WCAG 2.x contrast (relative luminance with sRGB linearization) and the compositing needed to measure translucent
/// colors on their real backdrop. Pure; no AppKit.
enum WCAGContrast {
    /// Text (normal size).
    static let text = 4.5
    /// Non-text UI (icons, focus indicators) and large text (≥ 18 pt, or ≥ 14 pt bold).
    static let nonText = 3.0
    /// The terminal's default foreground on its background (WCAG AAA body text).
    static let terminalDefault = 7.0
    /// An unfocused row selection against the sidebar: clearly visible (Kite Sky charter, item 3).
    static let unfocusedSelection = 1.6
    /// The branch popup's loading bars against the card: decorative, but visible (brief 29B fix 1 F6).
    static let skeleton = 1.2
    /// Dim (SGR 2) text on the light terminal: the user-approved exception (DECISIONS 2026-10-29).
    static let lightDimText = 3.0
    /// High Contrast's text design target (`themes.json`, `text: 7.0`): stricter, on top of `text`, never instead.
    static let highContrastText = 7.0

    static func relativeLuminance(_ color: RGBA) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.040_45 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }

    /// Ratio of two opaque colors, 1...21.
    static func ratio(_ first: RGBA, _ second: RGBA) -> Double {
        let lighter = max(relativeLuminance(first), relativeLuminance(second))
        let darker = min(relativeLuminance(first), relativeLuminance(second))
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// `top` drawn over the opaque `bottom` (source-over in sRGB, as AppKit composites).
    static func composite(_ top: RGBA, over bottom: RGBA) -> RGBA {
        let alpha = top.alpha
        return RGBA(
            red: top.red * alpha + bottom.red * (1 - alpha),
            green: top.green * alpha + bottom.green * (1 - alpha),
            blue: top.blue * alpha + bottom.blue * (1 - alpha)
        )
    }

    /// Contrast of `foreground` over `background`, each composited (in order) over the layers below it.
    static func ratio(foreground: RGBA, layers: [RGBA]) -> Double {
        let backdrop = flatten(layers)
        return ratio(composite(foreground, over: backdrop), backdrop)
    }

    /// The opaque color of `layers` stacked bottom-first (the first layer must be opaque).
    static func flatten(_ layers: [RGBA]) -> RGBA {
        guard var result = layers.first else {
            return RGBA(red: 1, green: 1, blue: 1)
        }
        for layer in layers.dropFirst() {
            result = composite(layer, over: result)
        }
        result.alpha = 1
        return result
    }

    /// A ratio with two decimals, for the report table.
    static func format(_ ratio: Double) -> String {
        String(format: "%.2f", ratio)
    }

    /// An SGR 2 (dim / faint) color as the contrast tables assume it: a fixed 50 % blend of the foreground toward the background
    /// (`NSColor.dimmedColor(towards:)`, `MacExtensions.swift:43`).
    static func halfDim(_ foreground: RGBA, on background: RGBA) -> RGBA {
        RGBA(
            red: (foreground.red + background.red) / 2,
            green: (foreground.green + background.green) / 2,
            blue: (foreground.blue + background.blue) / 2
        )
    }
}
