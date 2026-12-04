import AppKit
import CoreText
import TerminalCore
@testable import TerminalKit

/// Which font draws an agent glyph (step 50 X1b, A5), as the engine picks it: a cell path for the box-drawing
/// table's scalars, else `TerminalGlyphCache` (the face with its cascade, then CoreText's fallback) of the view's own
/// renderer.
@MainActor
enum AgentGlyphFonts {
    static let cellPath = "cell-path"
    static let none = "none"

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

    static func isColorEmoji(_ fontName: String) -> Bool {
        fontName.contains("Emoji")
    }
}
