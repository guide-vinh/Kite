import AppKit
import CoreText
import TerminalCore
@testable import TerminalKit

/// Which font draws an agent glyph on each engine (step 50 X1b, A5), as each engine picks it:
/// - Kite: a cell path for the box-drawing table's scalars, else `TerminalGlyphCache` (the face with its cascade,
///   then CoreText's fallback) of the view's own renderer.
/// - SwiftTerm: a cell path for U+2500–U+259F (`customBlockGlyphs`), else the font CoreText runs the glyph in when
///   it is laid out in SwiftTerm's face, derived as SwiftTerm's `FontSet` does (`NSFontManager.convert`).
@MainActor
enum AgentGlyphFonts {
    static let cellPath = "cell-path"
    static let none = "none"
    /// SwiftTerm's own renderers (`BoxDrawingRenderer`, `BlockElementMapping`).
    static let swiftTermPathRange: ClosedRange<UInt32> = 0x2500 ... 0x259F

    enum Face: String, CaseIterable, Sendable {
        case regular
        case bold
        case italic
        case boldItalic

        var sgr: String {
            switch self {
            case .regular: "0"
            case .bold: "1"
            case .italic: "3"
            case .boldItalic: "1;3"
            }
        }

        var kiteFace: TerminalFontFace {
            switch self {
            case .regular: .regular
            case .bold: .bold
            case .italic: .italic
            case .boldItalic: .boldItalic
            }
        }

        var swiftTermTraits: NSFontTraitMask {
            switch self {
            case .regular: []
            case .bold: [.boldFontMask]
            case .italic: [.italicFontMask]
            case .boldItalic: [.italicFontMask, .boldFontMask]
            }
        }
    }

    /// `cache` is the view's own (`TerminalGridRenderer.glyphs`), so the answer is the font that draws the glyph.
    static func kite(_ glyph: String, face: Face, cache: TerminalGlyphCache) -> String {
        guard let scalar = glyph.unicodeScalars.first else {
            return none
        }
        if TerminalBoxDrawingTable.shape(for: scalar) != nil {
            return cellPath
        }
        guard let found = cache.glyph(for: scalar, face: face.kiteFace) else {
            return none
        }
        return CTFontCopyPostScriptName(found.font) as String
    }

    static func swiftTerm(_ glyph: String, face: Face, font base: NSFont) -> String {
        guard let scalar = glyph.unicodeScalars.first else {
            return none
        }
        if swiftTermPathRange.contains(scalar.value) {
            return cellPath
        }
        let font = face == .regular ? base : NSFontManager.shared.convert(base, toHaveTrait: face.swiftTermTraits)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: glyph, attributes: [.font: font]))
        guard let run = (CTLineGetGlyphRuns(line) as? [CTRun])?.first,
              let attributes = CTRunGetAttributes(run) as? [NSAttributedString.Key: Any],
              let runFont = attributes[.font] as? NSFont
        else {
            return none
        }
        return CTFontCopyPostScriptName(runFont) as String
    }

    static func isColorEmoji(_ fontName: String) -> Bool {
        fontName.contains("Emoji")
    }
}
