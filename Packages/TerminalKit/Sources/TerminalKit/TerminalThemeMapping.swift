import AppKit
import CoreKit
import SwiftTerm

/// Converts CoreKit's UI-free `TerminalColor` into the AppKit and SwiftTerm color types.
enum TerminalThemeMapping {
    /// SwiftTerm stores channels as 16-bit values.
    private static let swiftTermChannelMax = Double(UInt16.max)

    static func nsColor(_ color: TerminalColor) -> NSColor {
        NSColor(
            srgbRed: CGFloat(color.red),
            green: CGFloat(color.green),
            blue: CGFloat(color.blue),
            alpha: CGFloat(color.alpha)
        )
    }

    /// SwiftTerm palette entries are opaque, so alpha is dropped.
    static func swiftTermColor(_ color: TerminalColor) -> SwiftTerm.Color {
        SwiftTerm.Color(
            red: channel(color.red),
            green: channel(color.green),
            blue: channel(color.blue)
        )
    }

    static func swiftTermPalette(_ palette: TerminalANSIPalette) -> [SwiftTerm.Color] {
        palette.colors.map(swiftTermColor)
    }

    private static func channel(_ value: Double) -> UInt16 {
        UInt16((value * swiftTermChannelMax).rounded())
    }
}
