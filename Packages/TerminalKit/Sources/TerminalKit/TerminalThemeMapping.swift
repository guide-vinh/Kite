import AppKit
import CoreKit

/// Converts CoreKit's UI-free `TerminalColor` into an AppKit color.
enum TerminalThemeMapping {
    static func nsColor(_ color: TerminalColor) -> NSColor {
        NSColor(
            srgbRed: CGFloat(color.red),
            green: CGFloat(color.green),
            blue: CGFloat(color.blue),
            alpha: CGFloat(color.alpha)
        )
    }
}
