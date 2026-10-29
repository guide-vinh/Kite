import AppKit
import os

/// Resolves the terminal font from Settings values, falling back to the monospaced system font.
enum TerminalFontResolver {
    @MainActor
    static func font(name: String, size: Double, logger: Logger) -> NSFont {
        let pointSize = CGFloat(size)
        if let font = NSFont(name: name, size: pointSize) {
            return font
        }
        logger.warning("Terminal font \(name, privacy: .public) not found; using the monospaced system font")
        return NSFont.monospacedSystemFont(ofSize: pointSize, weight: .regular)
    }
}
