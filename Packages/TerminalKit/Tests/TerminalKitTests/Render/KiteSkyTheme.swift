import CoreKit
import Foundation
import Testing

/// The Kite Sky terminal tokens read from `docs/design/themes/themes.json` (located from `#filePath`), so the
/// renderer tests use the real theme without colour literals (TE-REN-12).
enum KiteSkyTheme {
    enum Variant: String, CaseIterable, Sendable {
        case light
        case dark
    }

    private static let themeKey = "kiteSky"
    private static let hexRadix = 16
    private static let alphaSeparator: Character = "@"
    private static let hexPrefix = "#"

    static var themesURL: URL {
        var url = URL(filePath: #filePath)
        // Tests/TerminalKitTests/Render/KiteSkyTheme.swift → repository root is six levels up.
        for _ in 0 ..< 6 {
            url = url.deletingLastPathComponent()
        }
        return url.appending(path: "docs/design/themes/themes.json")
    }

    static func tokens(_ variant: Variant) throws -> [String: Any] {
        let data = try Data(contentsOf: themesURL)
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let theme = try #require(root[themeKey] as? [String: Any])
        return try #require(theme[variant.rawValue] as? [String: Any])
    }

    static func theme(_ variant: Variant) throws -> TerminalTheme {
        let tokens = try tokens(variant)
        let ansi = try #require(tokens["ansi"] as? [String]).map(color)
        try #require(ansi.count == 16)
        return try TerminalTheme(
            foreground: color(#require(tokens["TerminalForeground"] as? String)),
            background: color(#require(tokens["TerminalBackground"] as? String)),
            cursor: color(#require(tokens["TerminalCursor"] as? String)),
            selection: color(#require(tokens["TerminalSelection"] as? String)),
            ansi: TerminalANSIPalette(
                black: ansi[0], red: ansi[1], green: ansi[2], yellow: ansi[3],
                blue: ansi[4], magenta: ansi[5], cyan: ansi[6], white: ansi[7],
                brightBlack: ansi[8], brightRed: ansi[9], brightGreen: ansi[10], brightYellow: ansi[11],
                brightBlue: ansi[12], brightMagenta: ansi[13], brightCyan: ansi[14], brightWhite: ansi[15]
            )
        )
    }

    /// `#RRGGBB` or `#RRGGBB@alpha`.
    static func color(_ token: String) -> CoreKit.TerminalColor {
        let parts = token.split(separator: alphaSeparator)
        let hex = parts[0].dropFirst(hexPrefix.count)
        let rgb = UInt32(hex, radix: hexRadix) ?? 0
        let alpha = parts.count > 1 ? Double(parts[1]) ?? 1 : 1
        return CoreKit.TerminalColor(rgb: rgb, alpha: alpha)
    }
}
