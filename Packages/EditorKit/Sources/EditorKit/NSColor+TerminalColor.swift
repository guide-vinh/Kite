import AppKit
import CoreKit

extension NSColor {
    /// The sRGB `NSColor` for a CoreKit color value.
    convenience init(_ color: TerminalColor) {
        self.init(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }
}
