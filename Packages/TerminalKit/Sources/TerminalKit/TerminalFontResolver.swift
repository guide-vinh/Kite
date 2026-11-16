import AppKit
import os

/// Resolves the terminal font from Settings values, falling back to the monospaced system font, and attaches a
/// font cascade (`TerminalKitDefaults.fallbackFontNames`) so symbols the base font lacks (`✻` U+273B, `⎿` U+23BF,
/// used by Claude Code) come from a font that draws them in the cell instead of CoreText's generic fallback. `⎾ ⎿`
/// come from a cell-fitted entry (`TerminalCellFittedFallback`).
///
/// Limitation (SwiftTerm v1.19.0): the view derives bold/italic with `NSFontManager.convert(_:toHaveTrait:)`, and
/// its `FontSet` is internal. `convert` keeps the cascade of a named font (Menlo, Monaco, PT Mono …) but drops it
/// for the monospaced system font, so with that font only regular text uses the cascade there (step 43 report).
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
            .map { descriptor(of: $0, over: font) }
        guard !cascade.isEmpty else {
            return font
        }
        let descriptor = font.fontDescriptor.addingAttributes([.cascadeList: cascade])
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }

    /// The cascade entry for the fallback font `name` under `base`: cell-fitted for
    /// `TerminalKitDefaults.cellFittedFontName`, else the plain font at `base`'s size.
    private static func descriptor(of name: String, over base: NSFont) -> NSFontDescriptor {
        guard name == TerminalKitDefaults.cellFittedFontName else {
            return NSFontDescriptor(name: name, size: base.pointSize)
        }
        return TerminalCellFittedFallback.descriptor(
            name: name, scalars: TerminalKitDefaults.cellFittedScalars, base: base
        )
    }
}
