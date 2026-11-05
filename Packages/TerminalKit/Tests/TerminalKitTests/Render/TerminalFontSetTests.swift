import AppKit
import CoreText
import TerminalCore
@testable import TerminalKit
import Testing

/// The font set: four faces, each with the symbol cascade (TE-REN-02).
@MainActor
struct TerminalFontSetTests {
    private nonisolated static let symbols: [Unicode.Scalar] = ["\u{273B}", "\u{23BF}"]
    private nonisolated static let lastResortName = "LastResort"

    private nonisolated static var installedFallbacks: [String] {
        TerminalKitDefaults.fallbackFontNames.filter {
            NSFont(name: $0, size: CGFloat(RenderTestSupport.fontSize)) != nil
        }
    }

    @Test(
        .enabled(if: !installedFallbacks.isEmpty, "The host has none of TerminalKitDefaults.fallbackFontNames"),
        arguments: symbols
    )
    func claudeSymbolsResolveInEveryFace(symbol: Unicode.Scalar) throws {
        let cache = TerminalGlyphCache(fonts: RenderTestSupport.fonts())
        for face in TerminalFontFace.allCases {
            let glyph = try #require(cache.glyph(for: symbol, face: face), "\(symbol) has no glyph in \(face)")
            let name = CTFontCopyPostScriptName(glyph.font) as String
            #expect(name != Self.lastResortName, "\(symbol) in \(face) → \(name)")
            var units = Array(String(symbol).utf16)
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            #expect(CTFontGetGlyphsForCharacters(glyph.font, &units, &glyphs, units.count))
            #expect(glyphs[0] == glyph.glyph)
        }
    }

    @Test func facesCarryTraitsOrAreSynthesised() {
        let fonts = RenderTestSupport.fonts()
        #expect(CTFontGetSymbolicTraits(fonts.bold).contains(.traitBold))
        let italic = fonts.italic
        let isItalic = CTFontGetSymbolicTraits(italic).contains(.traitItalic)
        let isSkewed = CTFontGetMatrix(italic).c == TerminalRenderLayout.syntheticItalicSkew
        #expect(isItalic || isSkewed)
        #expect(fonts.face(for: [.bold, .italic]) == .boldItalic)
        #expect(fonts.face(for: [.bold]) == .bold)
        #expect(fonts.face(for: []) == .regular)
    }

    @Test func regularFaceIsTheExistingResolverFont() {
        let fonts = RenderTestSupport.fonts()
        let font = TerminalFontResolver.font(
            name: TerminalTestSupport.missingFontName, size: RenderTestSupport.fontSize,
            logger: TerminalTestSupport.logger
        )
        #expect(CTFontCopyPostScriptName(fonts.regular) == CTFontCopyPostScriptName(font as CTFont))
        #expect(CTFontGetSize(fonts.regular) == font.pointSize)
    }

    @Test func asciiComesFromTheFaceItself() throws {
        let fonts = RenderTestSupport.fonts()
        let cache = TerminalGlyphCache(fonts: fonts)
        for face in TerminalFontFace.allCases {
            let glyph = try #require(cache.glyph(for: "A", face: face))
            #expect(CFEqual(glyph.font, fonts.font(for: face)))
        }
    }
}
