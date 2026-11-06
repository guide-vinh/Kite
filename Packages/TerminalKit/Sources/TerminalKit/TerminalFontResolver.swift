import AppKit
import os

/// Resolves the terminal font from Settings values, falling back to the monospaced system font, and attaches a
/// font cascade (`TerminalKitDefaults.fallbackFontNames`) so symbols the base font lacks (`✻` U+273B, `⎿` U+23BF,
/// used by Claude Code) come from a font that draws them instead of CoreText's generic fallback.
///
/// Limitation (SwiftTerm v1.19.0): the view derives bold/italic with `NSFontManager.convert(_:toHaveTrait:)`,
/// which drops the cascade, and its `FontSet` is internal, so only regular-weight text uses the cascade.
enum TerminalFontResolver {
    @MainActor
    static func font(name: String, size: Double, logger: Logger) -> NSFont {
        let pointSize = CGFloat(size)
        let base: NSFont
        if let font = NSFont(name: name, size: pointSize) {
            base = font
        } else {
            // The font name is the user's setting: not logged (ADR 0031 D9, brief T18 F7).
            logger.warning("Terminal font from Settings not found; using the monospaced system font")
            base = NSFont.monospacedSystemFont(ofSize: pointSize, weight: .regular)
        }
        return withCascade(base, fontNames: TerminalKitDefaults.fallbackFontNames)
    }

    /// `font` with a cascade list of the installed fonts among `fontNames` (missing ones are skipped);
    /// `font` unchanged when none is installed.
    static func withCascade(_ font: NSFont, fontNames: [String]) -> NSFont {
        let cascade = fontNames
            .filter { NSFont(name: $0, size: font.pointSize) != nil }
            .map { NSFontDescriptor(name: $0, size: font.pointSize) }
        guard !cascade.isEmpty else {
            return font
        }
        let descriptor = font.fontDescriptor.addingAttributes([.cascadeList: cascade])
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }
}
